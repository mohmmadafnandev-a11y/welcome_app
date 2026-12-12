# Edge Functions

Two Supabase Edge Functions own all privileged backend work:

| Function | Responsibility |
| --- | --- |
| `generation-worker` | validate ownership/parameters, charge credits, orchestrate prompts, generate/edit images, store results, retries/cancel/refunds |
| `billing-worker` | plan summary, plan catalogue, credit history, pack catalogue, demo activation |

Shared modules live in `supabase/functions/_shared/`.

## Authentication model

The gateway JWT check is disabled with `--no-verify-jwt` because Supabase cannot
verify Firebase tokens. This is **not** an authentication bypass:

1. `requireFirebaseUser(request, firebaseProjectId)` reads
   `Authorization: Bearer <Firebase ID token>`.
2. It verifies signature via Google's Firebase secure-token JWKS
   (`jose@6.3.1`), issuer and audience.
3. It requires a valid `sub` and `email_verified === true`.
4. Only then is any database or provider work allowed.

`OPTIONS` returns CORS headers. `GET` on `billing-worker` returns a health object
without secrets. Any other unauthenticated request is rejected with 401/403.

## Secrets

Set once per project:

```bash
supabase secrets set \
  FIREBASE_PROJECT_ID=YOUR_FIREBASE_PROJECT_ID \
  OPENROUTER_API_KEY=YOUR_OPENROUTER_API_KEY \
  SILICONFLOW_API_KEY=YOUR_SILICONFLOW_API_KEY
```

Supabase injects `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` automatically.
Optional overrides:

```bash
supabase secrets set \
  OPENROUTER_MODEL=nvidia/nemotron-3.5-super-vl \
  SILICONFLOW_IMAGE_MODEL=Qwen/Qwen-Image \
  SILICONFLOW_EDIT_MODEL=Qwen/Qwen-Image-Edit-2509 \
  WORKER_CONCURRENCY=2
```

Never add these to `dart_defines.json` or any committed file. `billing-worker`
only needs `FIREBASE_PROJECT_ID` plus the injected Supabase values.

## Deploy

```bash
supabase functions deploy generation-worker --no-verify-jwt
supabase functions deploy billing-worker --no-verify-jwt
```

Or:

```powershell
$env:SUPABASE_PROJECT_REF = "your-project-ref"
powershell -ExecutionPolicy Bypass -File scripts/deploy-backend.ps1
```

The committed `supabase/config.toml` already marks both functions
`verify_jwt = false`, so `supabase functions deploy` without the flag also
respects the config.

Do not claim deployment succeeded until the CLI returns success.

## Local serving

Requires Docker and the Supabase CLI.

```powershell
Copy-Item supabase/functions/.env.example supabase/functions/.env
# fill it
supabase start
supabase functions serve generation-worker --env-file supabase/functions/.env
supabase functions serve billing-worker --env-file supabase/functions/.env
```

The local `.env` is ignored by Git. The functions still require a real Firebase
ID token; use a test account.

## Request contracts

`generation-worker` (`POST`, JSON):

| Action | Required |
| --- | --- |
| `start` | `projectId`, `jobId`, `clientRequestId` |
| `edit` | `projectId`, `jobId`, `clientRequestId`, `parentImageId`, `instruction`, `mode`, optional mask/replacement paths |
| `retry` | `jobId`, optional `outputId` |
| `resume` | `jobId` |
| `cancel` | `jobId` |
| `keep-edit` | `editId` |

`billing-worker` (`POST`, JSON): `summary`, `plans`, `history` (`limit`,
`offset`), `packs`, `upgrade` (`planId`).

The server ignores client-supplied UIDs, balances, prices, credit quantities and
plan allowances. It looks them up or computes them.

## Provider calls

- OpenRouter: structured thumbnail plan (server key).
- SiliconFlow: image generation and editing (server key).
- Google JWKS: Firebase token verification.
- No provider key reaches Flutter; provider text is mapped to safe errors.

## Logs and limits

- Errors log job/error codes, never tokens, keys or provider payloads.
- Generation failures are per-variation; one failed variation does not erase
  completed ones.
- Credits are charged atomically before job creation and refunded by the
  documented policy in `docs/part5/generation-billing.md`.
- If secrets are missing, functions fail closed with `not_configured` (503).

## Deno tests

Existing tests are in `supabase/functions/tests/`. They cover prompt, paths,
capabilities and SiliconFlow parsing. Run where Deno exists:

```bash
deno test --allow-env supabase/functions/tests
```

They were not executed in the Part 6 environment (Deno is not installed). This
is reported, not hidden.

## Smoke test

After deploying, with a real test Firebase ID token:

```bash
curl -sS -X POST "$SUPABASE_URL/functions/v1/billing-worker" \
  -H "Authorization: Bearer $FIREBASE_ID_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"action":"summary"}'
```

Expect account/plan JSON. A missing token must return 401. Never paste a real
token into a shared log.
