# Part 1 — Verification report

Date: 2026-12-08
Commit: `f2aae69` (Part 1: foundation, design system, glass shell and tests)
CI run: https://github.com/mohmmadafnandev-a11y/welcome_app/actions/runs/48003464385 — **success**

## Automated verification

| Check | Command | Result |
|---|---|---|
| Analyzer | `flutter analyze` | **0 issues** (local and CI) |
| Tests | `flutter test` | **16/16 passed** (local and CI) |
| Formatting | `dart format lib test` | applied, stable |
| Build | CI `flutter build apk --release` | **success** |
| APK | artifact `app-release-apk` | 46.8 MB |
| Design integrity | SHA-256 vs baseline | **146/146 unchanged** |
| Secrets/backends | scan `lib/**` | **0 matches** for firebase/supabase/openrouter/siliconflow/api keys/http |

## Implemented surface

- 36 Dart files, 1,877 lines in `lib/`
- 7 test files covering theme, glass, nav, shell, responsive, text scale, boot
- App identity: `com.stillcraft.app`, label StillCraft, minSdk 24, INTERNET
- Graphite launch background on both light and dark system themes
- Inter 400/500/600/700 bundled (no runtime download)
- `ScColors` ThemeExtension with explicit light/dark palettes and `lerp`
- Glass: `GlassSurface`, `GlassNavBar`, `GlassSheet`, `GlassDialog`; full /
  reduced / off qualities; one blur layer; `RepaintBoundary` isolation
- Components: primary/secondary/icon buttons, text/multiline/search fields,
  segmented control, card, section header, thumbnail card, reference tile,
  empty/skeleton/error states, responsive page
- Navigation: `StatefulShellRoute.indexedStack` over `/home`, `/gallery`,
  `/settings`; branch state retained; functional segmented filter in Gallery
- CI: analyze → test → APK

## Acceptance criteria

| # | Criterion | Status |
|---|---|---|
| 1 | Analyzer 0 issues; tests green | **Met** |
| 2 | Release APK builds with `com.stillcraft.app` | **Met** (CI) |
| 3 | Three-tab shell preserves state | **Met** (widget test) |
| 4 | Nav matches glass designs with clear active state | Implemented; structural tests pass. Pixel-level device comparison pending (no Android SDK/device on this machine) |
| 5 | Glass full and off modes, identical layout | **Met** (widget test) |
| 6 | No overflow 320–900 dp, 1.3× text | **Met** (widget tests) |
| 7 | Light and dark themes render correctly | **Met** (theme tests); formal WCAG audit deferred to Part 5 |
| 8 | Zero network calls, keys, backend refs | **Met** (scan) |
| 9 | Zero dead controls | **Met** (only nav and the segmented filter are interactive; info rows are static) |
| 10 | Zero fake content | **Met** (empty states only; no invented projects/user) |
| 11 | All 74 designs byte-identical | **Met** (146/146 hashes) |
| 12 | No Part 2–5 features | **Met** |

## Notes

- The previous placeholder Welcome screen and its no-op button were replaced;
  no other working code existed.
- `StillCraft-screens/` and `dist/` are ignored by Git and untouched.
- No API keys, service accounts, or backend packages were added.

## Known limitations

See `06-known-limitations.md`. Most important: Android SDK is absent locally,
so device-level visual/performance verification will be done once the SDK or
an emulator is available; CI builds remain the source of truth for APK builds.

## Gate

Part 1 is complete. Parts 2–5 have not been started. Awaiting approval.
