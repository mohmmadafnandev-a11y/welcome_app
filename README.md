# StillCraft

AI thumbnail studio for creators. Android-first Flutter application.

## Status

Part 4 — AI generation, orchestration, image editing and export.
Implemented and tested with mocked backends; live AI/Supabase generation
requires the migration, Edge Function deployment and secrets documented in
`docs/part4/setup.md`.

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

Not implemented (by design): credits, payments, subscriptions, social features,
account deletion and email/password changes. Masked inpainting is not claimed
because the configured provider endpoint documents no mask support.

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
  core/     config, theme, glass, shared widgets, layout
  services/ Firebase auth and Supabase profile services
  features/ auth, legal, projects, home, gallery, profile, settings
docs/part1/ architecture, screen inventory, design system, deps, limitations
docs/part2/ auth setup, architecture, verification, Supabase SQL
docs/part3/ project setup, Supabase SQL/RLS, storage, architecture, verification
docs/part4/ AI architecture, providers/prompts, jobs, editing, storage/security,
            setup, verification, generation SQL
supabase/functions/ generation-worker Edge Function + shared modules + Deno tests
```

## Design source

The 74 Stitch exports live in `StillCraft-screens/` (intentionally ignored by
Git, never modified). Baseline hashes: `docs/part1/design-baseline.sha256`.

## Build

Push to `main` triggers GitHub Actions: analyze → test → release APK artifact.
