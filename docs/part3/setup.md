# StillCraft — Part 3 setup

Part 3 adds real project persistence and private reference-image storage on
Supabase. Nothing here is faked: without the configuration below the app shows
an explicit "Project storage is not configured" error instead of sample data.

## 1. Prerequisites

Apply Part 2 first (`docs/part2/supabase_profiles.sql`) and make sure Firebase
is enabled as a Supabase third-party auth provider with the
`role: "authenticated"` custom claim. Part 3 policies depend on:

- `public.profiles (firebase_uid text primary key)`
- `auth.jwt() ->> 'sub'` returning the Firebase UID

## 2. Apply the migration

Run `docs/part3/supabase_projects.sql` in the Supabase SQL editor (or copy it
into `supabase/migrations/`). The script is re-runnable: it creates tables and
indexes if missing, replaces policies, re-applies grants and updates the
bucket configuration.

It creates:

| Object | Purpose |
| --- | --- |
| `public.projects` | One row per thumbnail project |
| `public.project_images` | Uploaded references and future generated images |
| `projects_identity_guard` / `project_images_identity_guard` | Keep ids and owners immutable on update |
| `project-media` bucket | Private image storage, 25 MiB limit, image MIME types only |
| `project_media_*_own` storage policies | Path-owner checks for read/write/delete |

## 3. Storage bucket

The migration creates the bucket. If you prefer the dashboard:

1. Storage → **New bucket** → name `project-media`.
2. **Public bucket: off.**
3. File size limit: **25 MB**.
4. Allowed MIME types: `image/jpeg`, `image/png`, `image/webp`, `image/heic`,
   `image/heif`.
5. Apply the four storage policies from the SQL file. They are documented in
   `docs/part3/storage.md`.

Never make this bucket public and never add a service-role key to the app. All
reads use one-hour signed URLs generated with the signed-in user's JWT.

## 4. What the app expects from the backend

| Rule | Enforced by |
| --- | --- |
| A user can only read/write their own projects and images | RLS on both tables |
| A user can only read/write objects under their own UID prefix | Storage RLS |
| An uploaded image must belong to a project the same user owns | Composite FK + RLS |
| `firebase_uid` cannot be changed after insert | Identity trigger + RLS check |
| Retrying a create/upload cannot duplicate rows | Client-stable ids + `upsert(onConflict: 'id')` |
| Unknown or removed images fail with a readable message | Repository error mapping |

## 5. Environment

The app uses the same build-time defines as Part 2. No new variables are
required:

```bash
flutter run --dart-define-from-file=/absolute/path/dart_defines.json
```

If Firebase/Supabase values are missing, project screens render a configuration
error and never substitute in-memory projects.

## 6. Storage layout

```
project-media/
  <firebase_uid>/
    projects/
      <project_id>/
        references/<image_id>.<jpg|png|webp|heic>
        generated/<image_id>.<jpg|png|webp|heic>
```

The bucket is private. Uploaded references and generated thumbnails use separate
folders and different `kind` values, so the gallery can never present a
reference as a generated thumbnail.

## 7. Manual verification against a real backend

These steps require real credentials and an Android device/emulator. They are
**not** covered by the mocked test suite.

1. Sign in, create a project with a title, keywords, two references, style
   `Gaming`, quantity `3X`, aspect ratio `9:16`.
2. Confirm rows:

   ```sql
   select id, firebase_uid, video_title, style, aspect_ratio, image_quantity
   from public.projects order by created_at desc limit 1;

   select id, kind, category, storage_path, size_bytes, width, height
   from public.project_images order by created_at desc limit 5;
   ```

3. Confirm objects exist in Storage under
   `<uid>/projects/<project_id>/references/…` and that opening one without a
   signed URL fails.
4. Open Gallery → Uploaded: both references appear with their categories.
   Gallery → Generated is empty and says generation arrives later.
5. Edit the project title and category; refresh the app and confirm persistence.
6. Duplicate the project: the copy has the same preferences and its own copied
   image objects.
7. Archive the copy, then restore it from Archive.
8. Delete the original project: its rows disappear and its objects are removed
   (or, if storage cleanup failed, remain private and unreachable).
9. While signed in as user B, attempt to select user A's rows with the anon key
   and A's project id. RLS must return no rows; object access must be denied.
10. Retry a create after an interrupted request (e.g. airplane mode during
    submit): only one project exists.

## 8. Known limitations

- Live RLS/storage verification requires a configured Supabase project and was
  not executed in this environment.
- The app cannot enforce bucket privacy client-side; verify it in the dashboard
  or with the SQL in section 7.
- Firebase users without the `authenticated` claim are denied by design.
- Storage cleanup after database deletion is best effort. Orphaned objects stay
  inside the owner's private prefix.
- Uploaded references are stored as-is (no server-side re-encoding or malware
  scanning); the client validates MIME signature, size and readable dimensions.
