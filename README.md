# StillCraft

AI thumbnail studio for creators. Android-first Flutter application.

## Status

Part 3 — Core application: projects, gallery and reference management.
Implemented and tested with mocked backends; live Supabase persistence requires
the migration and credentials documented in `docs/part3/setup.md`.

Implemented: Firebase email/password auth with verification, Google sign-in,
session restore and remember-me, terms gate, Supabase profile storage with RLS,
routing guards, account/settings/appearance screens, legal viewer, sign out,
project create/edit/duplicate/archive/delete, staged reference uploads to a
private Supabase bucket, generated/uploaded gallery, and image details.

Not implemented (by design): AI generation, image editing/inpainting, credits,
payments, subscriptions, social features, account deletion and email/password
changes.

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
```

## Design source

The 74 Stitch exports live in `StillCraft-screens/` (intentionally ignored by
Git, never modified). Baseline hashes: `docs/part1/design-baseline.sha256`.

## Build

Push to `main` triggers GitHub Actions: analyze → test → release APK artifact.
