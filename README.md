# StillCraft

AI thumbnail studio for creators. Android-first Flutter application.

## Status

Part 7 — premium UI/UX polish, motion and production readiness.
Every screen now shares one motion system, scroll behaviour, press feedback,
loading/empty/error treatment, form keyboard flow and feedback style. The look
and architecture are unchanged; see `docs/part7/polish.md`. Live Firebase and
Supabase operation still requires your projects, credentials and dashboard
configuration as described in `docs/part6/README.md`.

Implemented: Firebase email/password auth with verification, Google sign-in,
session restore and remember-me, terms gate, Supabase profile storage with RLS,
routing guards, account/settings/appearance screens, legal viewer, sign out,
project create/edit/duplicate/archive/delete, staged reference uploads to a
private Supabase bucket, generated/uploaded gallery, and image details.

Part 4 adds: provider-independent text orchestration and image generation behind
a secure Supabase Edge Function with Firebase JWT verification and SELECT-only
RLS; strict structured prompt validation; 1–5 variations, five aspect ratios,
seven styles plus AI recommendation; durable recoverable jobs with partial
failures, retries and cancellation; generated-image viewer; region/mask editor
with real coordinate mapping; before/after comparison; persistent editing
history; keep-changes; and real gallery save/share with graceful permission
denial.

Part 5 adds: a server-owned plan catalogue (Free, Starter, Pro) and credit
ledger; one-time welcome credits; configurable generation/edit costs; atomic
deduction and idempotent refunds for failed or cancelled variations; demo plan
activation controlled by a server switch and clearly labelled as a demo; plan
and balance surfaces on Home, Settings and Profile; credit history; a
catalogue-only credit-pack screen with no checkout; and a provider-agnostic
payment foundation. Final prices and monthly allowances are intentionally
undecided and render as "to be announced".

Part 6 adds: a production backend checklist and configuration layer; four
ordered Supabase migrations; `supabase/config.toml`; credential templates for
Flutter, local functions and CI; Firebase `role: authenticated` blocking/admin
tooling required by Supabase third-party auth; forced ID-token refresh after
sign-in/verification; optional secret-backed CI defines and release APK; and
operator documentation for Firebase, Supabase, database, Storage, Edge
Functions, GitHub secrets, testing and go/no-go verification.

Part 7 adds: a shared motion system (page transitions, tab fades, reduce-motion
support), one app-wide scroll behaviour, press feedback on cards and controls,
button loading states, layout-matched skeletons for billing screens, compact
empty states for reference lists and edit history, image fade-in without
flicker, keyboard-safe sheets and forms with autofill/focus order, consistent
success/error toasts, high-contrast glass fallback and touch-target/semantics
fixes. No new packages and no business-rule changes.

Not implemented (by design): real payments, checkout, paid subscriptions,
credit expiry jobs, social features, account deletion and email/password
changes. Masked inpainting is not claimed because the configured provider
endpoint documents no mask support.

Project screens show a configuration error rather than sample data when
Firebase/Supabase defines are absent.

## Requirements

- Flutter 3.47.2 / Dart 3.13.2
- Android SDK 24+ (builds also run in GitHub Actions)

## Run

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d <android-device> \
  --dart-define-from-file=/absolute/path/dart_defines.json
```

Without the defines the app opens a configuration screen and does not fake a
session. See `docs/part2/setup.md`.

## Structure

```
lib/
  app/      bootstrap, router, shell, app widget
  core/     config, theme, glass, motion, scroll, shared widgets, layout
  services/ Firebase auth and Supabase profile services
  features/ auth, legal, projects, home, gallery, profile, settings
docs/part1/ architecture, screen inventory, design system, deps, limitations
docs/part2/ auth setup, architecture, verification, Supabase SQL
docs/part3/ project setup, Supabase SQL/RLS, storage, architecture, verification
docs/part4/ AI architecture, providers/prompts, jobs, editing, storage/security,
            setup, verification, generation SQL
docs/part5/ plan/credit architecture, ledger, generation billing, security,
            setup, verification, payment foundation, billing SQL
docs/part6/ production backend audit, environment, Firebase/Supabase, database,
            Storage, functions, CI secrets, testing, verification
docs/part7/ UI/UX audit, motion, loading/empty states, performance, verification
scripts/    backend deploy/check, Firebase claims, RLS verification
firebase/   blocking functions for the Supabase role claim
supabase/   config.toml, ordered migrations, functions
supabase/functions/ generation-worker + billing-worker Edge Functions,
                    shared modules and Deno tests
```

## Design source

The 74 Stitch exports live in `StillCraft-screens/` (intentionally ignored by
Git, never modified). Baseline hashes: `docs/part1/design-baseline.sha256`.

## Build

Push to `main` triggers GitHub Actions: analyze → test → release APK artifact.
