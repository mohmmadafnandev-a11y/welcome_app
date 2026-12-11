# Part 4 — Providers, prompt orchestration and capabilities

All provider calls happen in `supabase/functions/_shared/` with service-role
secrets. None are shipped to the app.

## Text orchestration (OpenRouter)

Endpoint: `POST https://openrouter.ai/api/v1/chat/completions`.

- Uses `response_format: { type: "json_schema", json_schema: … }` with the
  strict `THUMBNAIL_PLAN_SCHEMA` and `provider.require_parameters: true`, so a
  provider that cannot honour the schema is not selected.
- The prompt contains the project title, description, keywords, thumbnail
  description, style, aspect ratio, requested variation count and reference
  metadata (category + short label). Reference files themselves are never sent
  to the text model.
- `validateThumbnailPlan` rejects anything the schema cannot guarantee:
  - exact variation count (1–5),
  - 1-based reference indices, or `0` only when no references exist,
  - no invented references when none were supplied,
  - every supplied reference mapped,
  - categories restricted to `character | background | object | other`,
  - bounded lengths for every field and prompt,
  - overlay text cannot be enabled with empty text.
- `buildFinalPrompt` combines one validated variation with the style
  instruction and ratio requirement. With no overlay it explicitly appends
  “No text, captions, letters, logos or watermarks.”

Reference images guide art direction via that written description only. The
text-to-image model does not receive the files.

## Image generation (SiliconFlow)

Endpoint: `POST https://api.siliconflow.cn/v1/images/generations`.

- One request per variation, run with bounded concurrency (default 2), never a
  fake batch.
- Payload uses only documented fields: `model`, `prompt`, optional
  `negative_prompt`, `image_size`, `seed`; edits add `image` (and up to
  `image2`/`image3`).
- `X-Enable-Watermark` is never sent, so the provider default (its explicit
  AI-generated mark) is not silently disabled.
- Results are downloaded server-side; the URL is never handed to the client.
  `content-length`, byte size and magic-byte sniffing (PNG/JPEG/WebP) are
  enforced before upload. Non-images are rejected with `provider_invalid`.
- Dimensions are read from real bytes; the DB output row stores width/height so
  the UI does not need another decode.

## Capability registry

`capabilities.ts` maps only verified sizes:

| Model | 16:9 | 1:1 | 9:16 | 4:3 | 3:4 |
| --- | --- | --- | --- | --- | --- |
| `Qwen/Qwen-Image` | 1664x928 | 1328x1328 | 928x1664 | 1472x1140 | 1140x1472 |
| `OpenMOSS-Team/MOSS-Image` | 1344x768 | 1024x1024 | 768x1344 | 1152x896 | 896x1152 |
| `Kwai-Kolors/Kolors` | — | 1024x1024 | 720x1280 | — | 960x1280 |

An operator can supply `SILICONFLOW_IMAGE_SIZES_JSON` (e.g.
`{"16:9":"1920x1080","1:1":"1024x1024"}`). Invalid or empty overrides are
ignored. Unknown models have no sizes and are refused.

The server validates:

- ratio: exactly `16:9, 1:1, 9:16, 4:3, 3:4`,
- style: `documentary, cinematic, cartoon, realistic, minimal, gaming, custom,
  ai_recommended`,
- variation count: integer 1–5,
- the selected ratio is present in the active model's size map.

Editing advertises `supportsMask: false`, `supportsBatch: false`,
`supportsReferenceImages: true`, `maxInputImages: 3`,
`preservesInputSize: true`.

## Failure mapping

Provider HTTP errors, timeouts and invalid bodies become typed, user-safe
`AppError`s (`rate_limited`, `provider_timeout`, `provider_unavailable`,
`provider_invalid`, `storage_failed`, …). Provider response text and secrets are
never returned to the app; only a safe code/message and retryability.
