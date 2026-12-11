# Part 4 — AI generation architecture

Part 4 adds AI thumbnail generation, durable jobs, image editing, before/after
comparison and export. It is provider-independent: the Flutter app talks only to
one secure Edge Function, and the provider/model layer lives on the server.

## Layers

```
Flutter UI
  Home / Project details / Generated image / Editor / Edit result / History
        │
GenerationActions (Riverpod)          prompts, validation, job controls
        │
GenerationRepository (interface)
        ├─ SupabaseGenerationRepository  (production)
        └─ FakeGenerationRepository      (tests only)
        │
Supabase Edge Function  `generation-worker`
        │  verifies Firebase ID token against Google JWKS
        │  verifies project ownership and email_verified
        │
_shared/
  prompt.ts        strict plan schema + validation + final prompt
  orchestrator.ts  OpenRouter structured text call
  capabilities.ts  verified size/ratio/style registry
  siliconflow.ts   image generation/edit + download + MIME sniffing
  job-runner.ts    durable state machine and storage writes
  db.ts            service-role database helpers
  paths.ts         ownership-safe storage paths
  firebase-auth.ts token verification
```

## Backends

- **Firebase Authentication** is the only identity source. The client sends its
  Firebase ID token in `Authorization: Bearer …`; the function verifies issuer,
  audience (Firebase project id), signature via Google JWKS and requires
  `email_verified`.
- **Supabase** stores projects (Part 3) and generation state (Part 4). All
  writes for generation/jobs/edits are performed by the Edge Function with the
  service role. Clients have SELECT-only RLS.
- **OpenRouter** produces a validated structured thumbnail plan.
- **SiliconFlow** produces images (`Qwen/Qwen-Image`) and edits
  (`Qwen/Qwen-Image-Edit-2509`).
- **Private Supabase Storage** holds reference images, generated images, masks
  and replacement references. Results are exposed through short-lived signed
  URLs only.

## Provider independence

The app never names a provider endpoint or key. The function returns provider
and model labels for transparency. Models and sizes are configuration:

| Setting | Default |
| --- | --- |
| `OPENROUTER_MODEL` | `nvidia/nemotron-3.5-super-vl` |
| `SILICONFLOW_IMAGE_MODEL` | `Qwen/Qwen-Image` |
| `SILICONFLOW_EDIT_MODEL` | `Qwen/Qwen-Image-Edit-2509` |
| `SILICONFLOW_IMAGE_SIZES_JSON` | unset (built-in verified map) |

Unknown models or models without a verified size map are reported as
unsupported (`capability_unavailable`) rather than guessed.

## Screens and routes

| Route | Screen |
| --- | --- |
| `/images/:imageId` | Generated thumbnail viewer (zoom, save, share, edit, history, delete, info) |
| `/images/:imageId/edit` | Region/mask editor and instruction form |
| `/edits/:jobId` | Edit progress, before/after, keep changes, open original/result |

Home shows active/failed jobs with real stages and counts; project details shows
the latest job card and generated variations; Gallery links generated images to
the viewer.

## Honesty rules

- No invented progress percentages: progress is `completed / requested`, and an
  indeterminate bar is labelled by the real backend stage.
- No automatic text overlays. Text is only requested when the validated plan
  explicitly enables it.
- No masked inpainting is claimed. Masks are rendered and stored as editing
  intent/history; the configured model is applied whole-image.
- Partial failures are preserved as failed outputs with retry actions.
