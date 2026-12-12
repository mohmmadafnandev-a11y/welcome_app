# Part 6 — production backend integration

Part 6 connects the existing StillCraft app to **real Firebase Authentication**
and **real Supabase database + Storage** without changing the UI or inventing
credentials. Everything that can be implemented offline is implemented; the
remaining steps are dashboard/credential actions listed below.

## Read in this order

1. [audit.md](audit.md) — what existed, what was missing, what changed.
2. [environment-setup.md](environment-setup.md) — where every value goes.
3. [firebase-setup.md](firebase-setup.md) — Firebase project, Google sign-in,
   email verification, custom role claim.
4. [supabase-setup.md](supabase-setup.md) — project, third-party auth, keys.
5. [database-setup.md](database-setup.md) — ordered migrations.
6. [storage-setup.md](storage-setup.md) — private bucket and policies.
7. [edge-functions.md](edge-functions.md) — generation and billing workers.
8. [github-secrets.md](github-secrets.md) — CI configuration and APK.
9. [testing.md](testing.md) — local and live test procedures.
10. [production-verification.md](production-verification.md) — go/no-go
    checklist.

## Files added by Part 6

| Path | Purpose |
| --- | --- |
| `.env.example` | complete placeholder reference (not read by Flutter) |
| `dart_defines.example.json` | copy to `dart_defines.json` for Flutter |
| `supabase/functions/.env.example` | local Edge Function environment |
| `supabase/config.toml` | CLI config, third-party auth slot, JWT mode |
| `supabase/migrations/*.sql` | four ordered, idempotent migrations |
| `firebase/functions/index.js` | blocking functions that set `role: authenticated` |
| `firebase.json` | Firebase Functions deploy config |
| `scripts/firebase-claims/set-role-claim.mjs` | backfill claim for existing users |
| `scripts/deploy-backend.ps1` | link, migrate, deploy functions |
| `scripts/check-config.ps1` | validate defines without printing values |

## Modified by Part 6

- `lib/services/auth/auth_service.dart` — best-effort forced ID-token refresh
  after register, email/password login, Google login and verification reload so
  the Supabase role claim is present immediately.
- `.github/workflows/android.yml` — optional, secret-backed build config.
- `.gitignore` — blocks credentials, service accounts and signing files.
- `README.md`, `docs/part2/setup.md` — point to the root define template.

## Quick start (after credentials exist)

```powershell
# 1. Copy and fill app config (ignored by Git)
Copy-Item dart_defines.example.json dart_defines.json
powershell -ExecutionPolicy Bypass -File scripts/check-config.ps1

# 2. Deploy database + functions (secrets must already be set)
$env:SUPABASE_PROJECT_REF = "your-project-ref"
powershell -ExecutionPolicy Bypass -File scripts/deploy-backend.ps1

# 3. Run the app
flutter run --dart-define-from-file=dart_defines.json
```

Without credentials the app still builds and opens the configuration-required
screen. It never fakes a session, upload, generation or purchase.
