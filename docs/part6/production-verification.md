# Production verification

Use this as the go/no-go checklist. Mark each item with a real observation; do
not mark an item passed because the code looks correct.

## Phase 1 — Configuration (no code changes)

- [ ] `dart_defines.json` exists, ignored by Git, all required keys filled.
- [ ] `scripts/check-config.ps1` passes and does not print values.
- [ ] No service-role or AI key exists in `dart_defines.json`.
- [ ] `flutter analyze` and `flutter test` pass locally.
- [ ] `supabase/config.toml` Firebase project ID replaced (local only).
- [ ] `.gitignore` covers `.env`, defines, service accounts, keystores.

## Phase 2 — Firebase

- [ ] Android app registered as `com.stillcraft.app`.
- [ ] Email/Password and Google providers enabled.
- [ ] Debug and release SHA-1/SHA-256 added.
- [ ] Web OAuth client ID copied to `GOOGLE_WEB_CLIENT_ID`.
- [ ] Custom claim `role: authenticated` present on a fresh test token.
- [ ] Verification email template reviewed.
- [ ] `firebase/functions` deployed **or** admin claim script run for all users.

## Phase 3 — Supabase

- [ ] Firebase added under Authentication → Third-Party Auth.
- [ ] Four migrations applied in order; no errors.
- [ ] Verification SQL: zero missing credit accounts.
- [ ] Verification SQL: zero duplicate welcome grants.
- [ ] `project-media` is private, 25 MiB, correct MIME list.
- [ ] `scripts/verify_rls.sql` prints RLS PASS and PRIVILEGE PASS.
- [ ] `billing_worker`/`generation_worker` secrets set.
- [ ] Both functions deployed with `--no-verify-jwt` and return 401 without a
      token.

## Phase 4 — Live functional tests

Run on a real Android device with a configured build.

### Auth

- [ ] Register → verification gate (no shell).
- [ ] Verify → terms → shell; profile row created.
- [ ] Sign out/in; relaunch restores session.
- [ ] Google sign-in success and cancellation.
- [ ] Password reset for known and unknown email.

### Data and Storage

- [ ] Create project; persists after restart.
- [ ] Upload references; paths start with the Firebase UID.
- [ ] Gallery shows only own images; signed URLs work.
- [ ] Second account cannot access the first account's project/image.
- [ ] Delete project; media cleaned up or inaccessible.

### Generation and billing

- [ ] Start generation; job status moves queued → preparing → generating →
      saving → completed.
- [ ] Kill/reopen the app; status is recovered from Supabase.
- [ ] 5 requested / 2 completed / 3 failed → balance charged for 2.
- [ ] Cancel before work or during queued work → correct refund.
- [ ] Retry a failed variation → new charge only for retried work.
- [ ] Insufficient credits → HTTP 402 message, no job row.
- [ ] Credit history matches the balance.
- [ ] Demo activation changes the plan and says “demo, no payment”.
- [ ] Purchase screen has no enabled buy action.

## Phase 5 — CI and release

- [ ] GitHub secrets added per [github-secrets.md](github-secrets.md).
- [ ] Workflow run is green and writes config without printing values.
- [ ] APK artifact downloads and installs.
- [ ] APK opens the login screen, not the configuration screen.
- [ ] Release signing keystore configured before public distribution.
- [ ] Release SHA added to Firebase/OAuth.

## Status summary to fill in

### A. Implemented and verified locally
Flutter analysis/tests, CI build, migrations and scripts written, config
templates and docs.

### B. Implemented but requires your credentials
Live auth, database, Storage, functions, real generation, Google sign-in,
cross-user verification.

### C. Requires manual dashboard configuration
Firebase providers/SHA/claims, Supabase third-party auth, secrets, bucket
verification, GitHub secrets, release signing.

### D. Successfully verified against live services
Only list items actually observed. At the time of writing: none.

### E. Not completed
Anything left unchecked above, with the exact blocker (credential, dashboard,
device or runtime).

## Rollback

- App: rebuild without defines → configuration screen; no data change.
- Functions: redeploy the previous version; database schema is additive.
- Database: do not drop tables to “reset”; export data first. Part 5 setup has a
  documented destructive rollback that removes credits/history.
