# Storage setup and verification

Supabase Storage is the only file store. Firebase Storage is not used.

## Bucket

Created by `20261202000000_projects_storage.sql`:

| Setting | Value |
| --- | --- |
| ID / name | `project-media` |
| Public | **false** |
| File size limit | 26,214,400 bytes (25 MiB) |
| MIME types | `image/jpeg`, `image/png`, `image/webp`, `image/heic`, `image/heif` |

Verify in Dashboard → **Storage** or with SQL:

```sql
select id, public, file_size_limit, allowed_mime_types
from storage.buckets where id = 'project-media';
```

If the bucket is missing, re-run migration 2. If it exists but is public, the
migration's `on conflict do update` sets `public = false` on re-run.

## Path contract

```
<firebase_uid>/projects/<project_id>/references/<image_id>.<ext>
<firebase_uid>/projects/<project_id>/generated/<image_id>.<ext>
<firebase_uid>/projects/<project_id>/masks/<edit_id>.png
<firebase_uid>/projects/<project_id>/replacements/<edit_id>.<ext>
```

- First folder must equal the JWT `sub` (Firebase UID).
- Second folder must be `projects`.
- Third folder must be a project owned by the caller for inserts/updates.
- The app stores the full object path in Postgres; it never builds a path from
  untrusted input at read time.

## Policies

| Policy | Operation | Rule |
| --- | --- | --- |
| `project_media_select_own` | select | owner folder |
| `project_media_insert_own` | insert | owner + `projects` folder + owned project |
| `project_media_update_own` | update | same as insert (idempotent upsert) |
| `project_media_delete_own` | delete | owner folder (cleanup after cascade) |

RLS on `storage.objects` is enforced for signing URLs too, because the client
requests signed URLs with its Firebase JWT.

## App behaviour

- Uploads validate type, size and image bytes before sending.
- Retries reuse the same image ID/path, overwriting instead of duplicating.
- Failed metadata inserts remove the orphaned object where possible.
- Reads use `createSignedUrl(path, 3600)`; URLs are cached for 3,510 seconds.
- Images are private; there is no public URL path.

## Manual verification (real account required)

1. Sign in on a real Android device.
2. Create a project and upload a reference image.
3. Storage → `project-media` → confirm the object is under
   `<your-uid>/projects/<project-id>/references/…`.
4. Copy the object URL without a signature in a private browser window; it must
   not load.
5. Sign in as a second account and try to open the first user's path directly
   through the app/API; it must be denied.
6. Delete the reference/project in the app; confirm the object is removed or
   cannot be listed by another user.

## Never do this

- Make `project-media` public.
- Add a broad `authenticated` policy without the owner-folder check.
- Upload files outside the owner path to “simplify” uploads.
- Store signed URLs in the database or commit them.
- Use the service-role key in Flutter to bypass Storage policies.
