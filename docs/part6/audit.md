# Part 6 audit — existing backend integration

Audited: Flutter app, Firebase auth, Supabase client, repositories/providers,
SQL migrations, Storage policies, Edge Functions, tests and CI.
Baseline: Part 5 commit `0d8b9af` (CI run `48936831229`, green).

## What already existed and is correct

| Area | Finding |
| --- | --- |
| Identity | Firebase only (`firebase_auth` 7.1). No Supabase Auth, no second provider. |
| Supabase auth bridge | `bootstrap.dart` supplies `accessToken` from `FirebaseAuth.currentUser?.getIdToken()`; the anon key is the only Supabase key in the app. |
| Profile sync | `sessionProfileProvider` creates/syncs `profiles` only after `emailVerified`; terms gate follows. |
| Data ownership | Repositories derive the UID from Firebase, never from method arguments; SQL policies compare `auth.jwt() ->> 'sub'`. |
| Storage | Private `project-media` bucket, 25 MiB, MIME allow-list, owner-prefixed paths, signed URLs, SELECT/INSERT/UPDATE/DELETE policies. |
| Schema | Profiles, projects, images, generation jobs/outputs, edits, plans, accounts, ledger, subscriptions and purchases already exist; no duplicate tables. |
| Generation | Durable jobs, Realtime + polling fallback, partial failure/retry/cancel, credits charged/refunded server-side. |
| Billing | `billing-worker`, atomic ledger RPCs, demo switch, SELECT-only client access. |
| Tests | 180 Flutter tests, including auth, routing, ownership fakes, generation lifecycle, billing and responsive matrices. |

## Gaps found and fixed in Part 6

| Gap | Risk | Fix |
| --- | --- | --- |
| No `supabase/migrations/` | SQL lived only in docs; deployment order was manual and easy to get wrong | Added four ordered, idempotent migrations + README |
| No `supabase/config.toml` | Function JWT mode and third-party auth were undocumented in code | Added config with `verify_jwt = false` for both functions and Firebase third-party auth slot |
| No env templates | Users had to guess every value/location | Added `.env.example`, `dart_defines.example.json`, `supabase/functions/.env.example` |
| `.gitignore` did not block `.env`, defines, service accounts, keystores | Credential leak risk | Added explicit ignore rules with example-file exceptions |
| Firebase users lacked the required Supabase `role: authenticated` claim | Supabase would execute as `anon` and RLS would deny everything | Added blocking-function source, admin claim script, and token force-refresh after sign-in/verification |
| First ID token after signup can predate the claim | Profile write could fail until relaunch | App force-refreshes the token after register/login/Google/verification |
| CI built without backend defines | Release artifact never carried real config even when secrets exist | Workflow writes `dart_defines.json` only when required secrets are present, then builds with it; otherwise builds honestly without config |
| No deploy/check scripts | Manual commands easy to miss | Added `deploy-backend.ps1` and `check-config.ps1` |
| No Part 6 operator documentation | Setup required reading Parts 2–5 and inferring | Added the 11 files in `docs/part6/` |

## Deliberately unchanged

- UI, navigation, design tokens and three-tab shell.
- Repository/provider interfaces and Riverpod patterns.
- Edge Function request/response contracts.
- SQL table names, columns, grants and policies (migrations are copies).
- Demo-only plan activation; no payment gateway and no invented prices.
- No Supabase Auth, Firestore or Firebase Storage.

## Requires credentials or dashboards (cannot be completed here)

1. Firebase project + Android app + SHA-1/SHA-256, Email/Password and Google providers, Web OAuth client.
2. Deploying blocking functions (Identity Platform/Blaze) or running the admin claim script.
3. Supabase project, Firebase third-party auth integration, anon key/URL.
4. `supabase link`, `db push`, function secrets and deployment.
5. Real-device Google sign-in and cross-user RLS verification.
6. Release signing keystore (the current release build uses debug signing).

## Verification boundary

All Flutter analysis/tests and the CI APK build are real. No claim is made that
Firebase, Supabase, RLS, Storage policies or Edge Functions were exercised
against live services in this environment.
