# StillCraft — Part 3 storage and RLS

This document explains the private media model behind projects. The executable
version is in `docs/part3/supabase_projects.sql`.

## Bucket

| Setting | Value |
| --- | --- |
| Bucket id / name | `project-media` |
| Public | **false** |
| File size limit | 25 MiB |
| Allowed MIME types | `image/jpeg`, `image/png`, `image/webp`, `image/heic`, `image/heif` |

The Flutter app never receives a service-role key. It authenticates Supabase
with the Firebase ID token (`Supabase.initialize(accessToken: …)` from Part 2),
so every query and storage call executes as the `authenticated` role with the
Firebase UID in `auth.jwt() ->> 'sub'`.

## Path contract

```
<firebase_uid>/projects/<project_id>/references/<image_id>.<ext>
<firebase_uid>/projects/<project_id>/generated/<image_id>.<ext>
```

- The first folder is always the owner UID.
- `references` holds uploaded references; `generated` is reserved for future
  AI output.
- `image_id` is generated once per file and reused on retry, so an interrupted
  upload overwrites the same object instead of creating a second one.
- The database stores the full object path in `project_images.storage_path`.
  Paths are never assembled from untrusted input at read time.

## Storage policies

All four policies are restricted to `bucket_id = 'project-media'`.

| Policy | Operation | Check |
| --- | --- | --- |
| `project_media_select_own` | select | first path folder equals JWT `sub` |
| `project_media_insert_own` | insert | owner prefix + folder 2 is `projects` + project row belongs to the caller |
| `project_media_update_own` | update | same as insert (used by `upsert: true`) |
| `project_media_delete_own` | delete | owner prefix only |

Delete intentionally does not require the project row to still exist: project
deletion removes database rows first, then performs best-effort object cleanup.
A stricter check would make cleanup always fail after the cascade.

## Table-level RLS

Both `public.projects` and `public.project_images` have RLS enabled and forced.
Every policy compares the row's `firebase_uid` with `auth.jwt() ->> 'sub'`:

- `select` / `update` / `delete` use `using`.
- `insert` / `update` also use `with check`, so a client cannot create or move a
  row into another user's account.
- `project_images` has a composite foreign key `(project_id, firebase_uid)` to
  `projects (id, firebase_uid)`. Even a direct insert cannot attach an image to
  someone else's project.

## Why UPDATE is granted on identity columns

The repository uses `upsert(..., onConflict: 'id')` for project creation,
reference metadata and retries. PostgREST's merge-duplicates path issues
`ON CONFLICT DO UPDATE` for every column in the payload, including `id`,
`project_id` and `firebase_uid`. Column-level `UPDATE` grants are therefore
granted for all columns, and two `before update` triggers reject any change to
those identity fields. RLS still scopes every row to the JWT subject:

- `projects`: `id` and `firebase_uid` immutable.
- `project_images`: `id`, `project_id` and `firebase_uid` immutable.

This keeps retries idempotent without allowing ownership changes.

## Signed URLs

- Objects are private; the client calls `createSignedUrl(path, 3600)`.
- `SupabaseProjectRepository` caches one signed URL per path for 3,510 seconds
  (one hour minus 90 seconds of clock skew).
- Image widgets decode at a bounded cache width (240–1400 px depending on the
  surface) to avoid full-resolution decodes in the grid.

## Client-side guarantees

Even before a request reaches Supabase:

- `ProjectRepository` never accepts an owner parameter; the repository derives
  the UID from the current Firebase session.
- `ownsProject` guards stale UI state.
- `validateReferenceFile` rejects empty files, files over 25 MB and unsupported
  types; `appearsToBeImageBytes` rejects renamed non-images.
- Paths are validated against `^[A-Za-z0-9_-]{1,100}$` for project/image ids.
- A failed metadata insert after a successful upload is cleaned up by removing
  the orphaned object when no row exists.
