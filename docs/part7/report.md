# Part 7 — report

Scope: refinement only. No redesign, no new navigation, no new packages, no
database or backend changes, no Part 8 work.

## 1. Audit

Every screen, shared widget, theme token, glass primitive, dialog, sheet,
loading path, error path, router guard and test was read before changing
anything. Findings and their fixes are listed in `docs/part7/polish.md`.

## 2. Screens touched

Auth: splash, login, register, verify email, forgot password, terms.
Core: home, gallery, settings, profile, archive.
Projects: project details, project editor, reference editor, duplicate dialog,
confirmations, project menu.
Billing: overview, plans, plan details, credit history, credit packs.
Generation: editor, result, generated image viewer, image editor, edit history.
Shell: router, app shell, glass nav bar. Plus the 404 route.

## 3. Motion

- `ScMotion` centralises 140/240/320/200 ms durations and the standard curves.
- `scSlidePage`, `scFadePage`, `scRisePage` are the only page transitions.
- Tab switches cross-fade the existing shell, so branch state survives.
- `ScContentSwitcher` cross-fades loading → error → content.
- `ScPressable` gives cards a 1.5% press scale.
- All of it collapses to zero duration when `MediaQuery.disableAnimations` is
  true. No looping decorative animation exists anywhere.

## 4. Loading

Skeletons mirror the final layout for billing, plans, plan details, history,
credit packs, project grids and edit history. `ScLoadingView` is used only for
single-object screens (viewer, editor, comparison). Buttons own their spinner
and block re-entry. No fake progress, no invented percentages.

## 5. Empty states

Every empty state is an `ScEmptyState` (full or `compact`), states the real
reason and only offers actions that work. Home, gallery, projects, archive,
reference list and edit history were unified.

## 6. Dialogs and sheets

Destructive confirmations are non-dismissible while busy and wrapped in
`PopScope`. Sheets take the keyboard inset, so fields and primary actions stay
visible. Duplicate/discard dialogs report the real pending state.

## 7. Images

`ScRemoteImage` fades the decoded frame in, keeps `gaplessPlayback`, uses a
`RepaintBoundary` and a stable placeholder box. Decode widths stay bounded
(140–1800 px depending on surface). Key images carry semantic labels.

## 8. Keyboard and responsiveness

Login and register chain focus with next/done actions and autofill hints inside
an `AutofillGroup`. Editors dismiss the keyboard on drag. The responsive matrix
(320/360/393/430/900 dp at 1.3× text, dark and light) passes with no overflow.

## 9. Glass

`GlassSurface` falls back to an opaque token colour in high-contrast mode.
Inline controls use reduced blur quality; navigation, sheets and dialogs keep
the full material. Viewer toolbar follows the global glass quality preference.

## 10. Performance

No per-frame work added: static skeletons, one-shot fades, one shared scroll
behaviour, one animation controller (the shell fade). No new isolates or
listeners. Blur stays out of scrolling content where possible.

## 11. Accessibility

Nav destinations expose label + selected state; icon buttons have semantics and
44 dp minimums; the home account and credit shortcuts are 44 dp; headers are
marked as headers; text scales to 1.3× without clipping.

## 12. Production findings

- Android manifest is minimal and correct (INTERNET, legacy storage ≤ API 29).
- `minSdk 24`, application id `com.stillcraft.app`.
- Release builds currently use the debug signing config. A real keystore is
  required before any store upload; this is unchanged from Part 6 and is not
  something that can be fixed without your key.
- No `print`/`debugPrint` calls remain in `lib/`.

## 13. Files

New: `lib/core/motion/{sc_motion,sc_page_transition,sc_content_switcher,sc_pressable}.dart`,
`lib/core/scroll/sc_scroll_behavior.dart`,
`lib/core/widgets/feedback/sc_toast.dart`,
`lib/core/widgets/states/sc_loading_indicator.dart`,
`test/widgets/polish_components_test.dart`, `docs/part7/`.
Modified: 53 files (router, shell, glass, theme, buttons, inputs, cards, images,
states, billing, generation, projects, auth, settings, profile, README).

## 14. Dependencies

None added, none removed, no version bumps. `pubspec.yaml` is unchanged.

## 15. Analyze

`flutter analyze` → `No issues found!` (158 files formatted).

## 16. Tests

`flutter test` → 192 passing, 0 failing. Seven new tests cover button loading
and tap blocking, compact empty states, content switching, disabled segmented
control, reduce-motion detection and scroll physics. One existing test was
updated because the stale "generation unavailable" copy was removed on purpose.

## 17. CI

GitHub Actions `Build APK` runs `flutter pub get`, analyze, tests and a release
build, uploading the `app-release-apk` artifact. Run for `88eaec4` is recorded
with the push; the artifact is the installable build.

## 18. Known issues

- Release signing still uses the debug config (pre-existing).
- No integration test drives a real Supabase or Firebase project.
- Physical-device frame timing is unmeasured here.

## 19. Device-only items

Back-gesture feel, keyboard resize behaviour, blur cost on low-end GPUs, gallery
export on API 24–29, and 60/90/120 Hz smoothness can only be judged on hardware.

## 20. Live-configuration items

Firebase project + SHA fingerprints, Supabase URL/anon key, four migrations,
Edge Function secrets, Storage bucket policies and the `role: authenticated`
claims hook must come from your accounts. Nothing in this repository pretends
they are live.
