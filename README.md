# StillCraft

AI thumbnail studio for creators. Android-first Flutter application.

## Status

Part 1 — Foundation, architecture and design system. Complete and awaiting
approval before Part 2 (authentication).

Implemented: design tokens, light/dark themes, Inter typography, Liquid Glass
system, reusable component library, three-tab navigation shell with state
preservation, responsive foundation, tests and CI verification.

Not implemented (by design): authentication, projects, uploads, AI generation,
editing, archive, settings actions.

## Requirements

- Flutter 3.47.2 / Dart 3.13.2
- Android SDK 24+ (builds also run in GitHub Actions)

## Run

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d <android-device>
```

## Structure

```
lib/
  app/      router, shell, app widget
  core/     theme, glass, shared widgets, layout
  features/ home, gallery, settings
docs/part1/ architecture, screen inventory, design system, deps, limitations
```

## Design source

The 74 Stitch exports live in `StillCraft-screens/` (intentionally ignored by
Git, never modified). Baseline hashes: `docs/part1/design-baseline.sha256`.

## Build

Push to `main` triggers GitHub Actions: analyze → test → release APK artifact.
