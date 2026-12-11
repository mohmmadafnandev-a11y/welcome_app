# Part 4 — Verification

Verified locally on 2026-12-10 with mocked backends. No live provider keys,
Supabase project, Edge deployment, emulator or physical device were available,
so live AI/persistence/export remains configuration-blocked.

## Static analysis

```
flutter analyze
No issues found!
```

## Flutter tests

```
flutter test
All tests passed!
```

Part 4 adds 43 tests:

| Area | Covered |
| --- | --- |
| Domain | job/output/edit parsing, clamping, statuses, partial failure, retryability, lineage fields |
| Actions | start ids, archived refusal, mask/replacement upload, instruction validation, unsupported MIME, retry/cancel/keep, stale-job recovery, unavailable configuration |
| Mask | normalized coordinate mapping, clamping, real PNG dimensions, single-point strokes, 4096 clamp, decode size, painter safety |
| Before/after | initial value, drag/tap changes, label visibility, narrow width |
| Home | real stage/counts, cancel, stale recovery, partial failure + retry |
| Project | generate sheet from project settings, start call, honest copy |
| Export | save, share, permission denial message, info sheet |
| Editor | load, short-instruction rejection, draw/undo/redo/clear, duplicate-submit guard, progress, completed result, before/after, keep changes |
| History | completed and failed edits, kept label, open result |
| Responsive | viewer + project at 320/360/393/430/900 dp at 1.3× text |
| Regression | existing Part 1–3 tests updated where Part 4 replaced placeholder copy/actions |

Widget tests never call OpenRouter, SiliconFlow, Firebase or Supabase. The
repository, export service, picker and auth are fakes.

## Deno tests

Written under `supabase/functions/tests/`:

- `prompt_test.ts` — plan validation, exact variation count, invented/missing
  references, overlay rules, prompt assembly, truncation bounds.
- `capabilities_test.ts` — verified sizes, unknown models, unsupported ratios,
  env overrides, mask/batch flags, ratio/style/count validation.
- `siliconflow_test.ts` — payload fields, watermark omission, base64/URL parsing,
  MIME sniffing, PNG/JPEG/WebP dimensions, downloads, provider error mapping.
- `paths_test.ts` — id/path validation, owner prefixes, traversal rejection,
  storage path builders, extensions.

Run with:

```bash
cd supabase/functions
deno test --allow-env tests
```

**Not executed locally:** Deno is not installed in this environment. These tests
are marked written-but-not-run; CI currently runs Flutter analyze/test/APK only.

## Not live-verified (configuration-blocked)

- Real OpenRouter plan generation and model id availability.
- Real SiliconFlow image/edit requests, watermark behaviour, response parsing.
- Supabase migration, RLS, Realtime and signed URLs against a real project.
- Edge Function deployment and Firebase JWKS verification.
- On-device photo permission prompts, gallery save, share sheet, keyboard and
  picker behaviour (no emulator/device was used, by request).
- Masked inpainting: unsupported by the documented provider endpoint and
  intentionally not claimed.

## Known limitations

- Text-to-image references are described to the text model, not sent as image
  conditioning.
- Region selections are stored as masks but edits run whole-image.
- Provider watermark default is left enabled.
- No credits/payments/subscriptions; no social features (out of scope).
