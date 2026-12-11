# Part 4 — Storage, RLS and security

## Storage layout

Bucket: `project-media` (private).

```
<uid>/projects/<projectId>/references/<imageId>.<ext>   Part 3
<uid>/projects/<projectId>/generated/<imageId>.<ext>    Part 4 results
<uid>/projects/<projectId>/masks/<editId>.png           Part 4 intent
<uid>/projects/<projectId>/replacements/<editId>.<ext>  Part 4 references
```

Only the owner can read/write their `<uid>/` prefix. Clients read images through
short-lived signed URLs created by the Part 3 repository (`SIGNED_URL_SECONDS`,
default 900). Generated and edited images remain private.

`paths.requireOwnedProjectPath` re-validates every client-supplied mask or
replacement path against `<uid>/projects/<projectId>/(masks|replacements)/…`,
rejecting traversal, backslashes, other users/projects and other folders.

## Database security

`docs/part4/supabase_generation.sql` enables RLS and creates SELECT-only policies
for `generation_jobs`, `generation_outputs` and `image_edits`, scoped to
`auth.uid() = firebase_uid`. There are no client INSERT/UPDATE/DELETE policies.

All writes are performed inside the Edge Function with the service role, after:

1. verifying the Firebase ID token (issuer, audience, Google JWKS signature),
2. requiring `email_verified`,
3. loading the project and checking `firebase_uid = uid`,
4. validating the requested action, ids, ratio/style/count, references and
   storage paths.

The function does not trust client user ids. `MAX_REFERENCE_IMAGES`,
provider timeouts, worker concurrency and size maps are server-controlled.

## Secrets

Edge Function secrets only:

```
SUPABASE_URL
SUPABASE_SERVICE_ROLE_KEY
FIREBASE_PROJECT_ID
OPENROUTER_API_KEY
SILICONFLOW_API_KEY
# optional
OPENROUTER_MODEL
SILICONFLOW_IMAGE_MODEL
SILICONFLOW_EDIT_MODEL
SILICONFLOW_IMAGE_SIZES_JSON
PROJECT_MEDIA_BUCKET
SIGNED_URL_SECONDS
MAX_REFERENCE_IMAGES
PROVIDER_TIMEOUT_MS
ORCHESTRATION_TIMEOUT_MS
WORKER_CONCURRENCY
STALE_OUTPUT_MINUTES
```

No AI key, service-role key or provider endpoint is present in the Flutter app or
its dart-defines. Provider responses and secrets are never returned to clients;
errors are reduced to safe codes/messages.

## Identity and lineage

`project_images.parent_image_id` records edit lineage. A DB trigger rejects
changes to identity columns after insert. Deleting a generated image removes its
dependent edits; the project cover is cleared if it pointed at that image.

## Threat notes

- Replay/duplicate submit: unique `(firebase_uid, client_request_id)`.
- Path injection: strict id/path regexes and prefix checks.
- SSRF: the provider response URL is fetched server-side with a timeout and byte
  limit; the client never fetches provider URLs.
- Content spoofing: magic-byte sniffing, size limits and dimension parsing.
- Prompt injection from provider output: the plan is validated structurally; no
  model-provided text is executed or used as a path/id.
