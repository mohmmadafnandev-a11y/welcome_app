# Part 7 — premium UI/UX polish, motion and production readiness

Part 7 refines the existing StillCraft app. It does not redesign screens, add
navigation, introduce a new visual identity or change authentication, billing or
credit rules.

## Audit summary

The app already had a solid foundation: Stitch colour tokens, Inter typography,
three-tab glass navigation, reusable buttons/fields/cards, glass sheets and
dialogs, empty/error states, skeletons, responsive grids and 185 tests.

Gaps found:

| Area | Finding |
| --- | --- |
| Page transitions | Only create/edit flows had a custom transition; every other push used the platform default |
| Tab changes | `IndexedStack` switched instantly with no fade |
| Scroll feel | Mixed physics, per-page configuration, Android glow |
| Press feedback | Ripple only; cards and icon buttons did not respond to press |
| Loading | Several screens used a bare centred spinner; billing had no skeleton |
| Empty states | Reference list and edit history used a plain text line |
| Images | No fade-in, possible flash when a signed URL refreshed |
| Sheets | No keyboard inset handling; long sheets could be overlapped |
| Forms | Missing focus order/next actions on registration; no autofill hints |
| Stale copy | Project editor still said generation was unavailable |
| Feedback | Ad-hoc snackbars in the plan screen; duplicate messages not de-duplicated |
| Accessibility | Some small touch targets; icon buttons lacked explicit semantics |
| Glass | No high-contrast fallback; inline glass used full-strength blur |

## Motion system

`lib/core/motion/` now owns:

- `sc_motion.dart` — durations (140/240/320/200 ms), curves and reduce-motion.
- `sc_page_transition.dart` — restrained horizontal slide (`scSlidePage`),
  fade/rise for onboarding (`scFadePage`), full-screen rise (`scRisePage`).
- `sc_content_switcher.dart` — fade/rise when loading, error or content
  replaces each other.
- `sc_pressable.dart` — 1.5% press scale with the standard ink ripple.

Reduced motion (`MediaQuery.disableAnimations`) removes all of it while keeping
layout identical.

## Scrolling

`ScScrollBehavior` is applied to `MaterialApp`: rubber-band physics on every
platform, no glow/stretch indicator and no scrollbars on touch. All lists and
grids share it, including sheets and dialogs.

## Loading, empty and error states

- Billing overview, plans, plan details, credit history and credit packs:
  layout-matched skeletons and content cross-fades.
- Edit history: skeleton, retryable error, compact empty state.
- Reference list: compact empty state with a truthful action.
- Splash, image viewer, image editor, edit result: labelled loading views.
- Home credit chip: skeleton while the server balance loads.
- Buttons: `loading` support on primary and secondary buttons; auth, terms,
  project create/edit, duplicate, edit and demo activation use it.
- Errors remain inline or toast-based, with retry actions where a retry is real.

## Images

- `ScRemoteImage` fades the decoded bitmap in, uses `gaplessPlayback` and a
  `RepaintBoundary`, and keeps a stable placeholder so grids never jump.
- Bounded `cacheWidth` values are unchanged, preserving memory behaviour.
- Semantic labels added to key project/thumbnail images.

## Forms and keyboard

- Register and login have focus nodes, next/done actions and autofill hints.
- Text fields are wrapped in an `AutofillGroup`.
- The project editor and image editor dismiss the keyboard on drag and block
  back navigation while saving.
- Glass sheets add the keyboard inset so fields and actions stay visible.

## Glass

- `GlassSurface` falls back to an opaque surface in high-contrast mode, keeping
  layout and contrast intact.
- Inline segmented-control glass uses reduced blur quality; navigation and
  sheets keep the full material.
- The image viewer toolbar honours the global glass quality instead of a fixed
  blur.

## Feedback

`showScToast` provides one success/error treatment with an icon, de-duplicates
messages and never announces an operation before it completes. The plan screen
and project actions now use it.

## Accessibility

- Nav items expose selected state and labels.
- Icon buttons have explicit semantics and at least 44 dp targets.
- Account and credit shortcuts now meet 44 dp.
- Empty/error/loading states keep text and actions readable at large text.
- Reduce-motion and high-contrast preferences are respected.

## Performance

- No new packages.
- One shared scroll behaviour; no per-item scroll animations.
- Static skeletons (no continuous shimmer), one-off fades only.
- Blur kept out of scroll content where possible.
- Animation controllers are only created by the shell fade and disposed with it.

## Verification

- `flutter analyze` — no issues.
- `flutter test` — 192 tests pass (7 new component tests).
- Tests added: loading states block taps, compact empty state, content switch,
  disabled segmented control, reduce-motion detection, scroll physics.

## Not verified here

- Physical Android device, gesture navigation and performance profiling.
- Live Firebase/Supabase data, generation and export.
- Release-signed APK and Play distribution.
- Real Google sign-in fingerprints.

These require credentials, a device and a release keystore.
