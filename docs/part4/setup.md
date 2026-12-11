# Part 4 — Setup

## 1. Apply the database migration

In the Supabase SQL editor, run `docs/part4/supabase_generation.sql` after the
Part 3 project migration. It is idempotent (`if not exists` / `drop … if
exists`) and creates:

- `project_images.parent_image_id` + immutable-identity trigger,
- `generation_jobs`, `generation_outputs`, `image_edits`, indexes and
  `updated_at` triggers,
- SELECT-only RLS policies and grants,
- Realtime publication entries for jobs and outputs.

## 2. Storage

Reuse the Part 3 private `project-media` bucket. Part 4 writes only under
`<uid>/projects/<projectId>/{generated,masks,replacements}/`. No public bucket or
public URL is required.

## 3. Edge Function secrets

```bash
supabase secrets set \
  FIREBASE_PROJECT_ID=<firebase-project-id> \
  OPENROUTER_API_KEY=<key> \
  SILICONFLOW_API_KEY=<key>
# SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.

# optional overrides
supabase secrets set \
  OPENROUTER_MODEL=nvidia/nemotron-3.5-super-vl \
  SILICONFLOW_IMAGE_MODEL=Qwen/Qwen-Image \
  SILICONFLOW_EDIT_MODEL=Qwen/Qwen-Image-Edit-2509 \
  WORKER_CONCURRENCY=2
```

`SILICONFLOW_IMAGE_SIZES_JSON` is only needed for a model outside the verified
registry, for example:

```bash
supabase secrets set SILICONFLOW_IMAGE_SIZES_JSON='{"16:9":"1664x928","1:1":"1328x1328","9:16":"928x1664","4:3":"1472x1140","3:4":"1140x1472"}'
```

## 4. Deploy the function

The function verifies the Firebase token itself, so JWT verification is
disabled at the gateway:

```bash
supabase functions deploy generation-worker --no-verify-jwt
```

Keep the function's CORS handling enabled (it answers `OPTIONS`). The function
requires outbound access to `openrouter.ai`, `api.siliconflow.cn` and Google's
JWKS endpoint.

## 5. Flutter defines

The app does not need any new AI keys. Part 2 defines remain sufficient:

```bash
flutter run -d <device> \
  --dart-define-from-file=/absolute/path/dart_defines.json
```

Expected app-side defines: `FIREBASE_*`, `SUPABASE_URL`,
`SUPABASE_ANON_KEY`, optional `GOOGLE_WEB_CLIENT_ID`.

## 6. Android permissions

Part 4 adds:

- `WRITE_EXTERNAL_STORAGE` with `maxSdkVersion="29"`,
- `requestLegacyExternalStorage="true"` for Android 10 gallery saves.

`share_plus` and the system photo picker need no extra storage permission on
Android 11+. Save/Share request permission only when tapped; denial shows a
message and leaves the image intact.

## 7. Verification commands

```bash
flutter pub get
flutter analyze
flutter test
cd supabase/functions && deno test --allow-env tests
```

Live generation additionally requires all secrets above, the migration applied
and the function deployed.
