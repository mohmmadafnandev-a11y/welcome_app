# StillCraft — Architecture (Part 1)

## Decisions

| Decision | Choice | Reason |
|---|---|---|
| State management | Riverpod 3.5 (`flutter_riverpod`) | Single system, testable, no BuildContext coupling |
| Routing | go_router 18.2 | Declarative routes, nested `StatefulShellRoute` |
| Navigation model | 3-branch `StatefulShellRoute.indexedStack` | Preserves tab state, matches the product shell |
| Backend | None in Part 1 | Auth/storage arrive in Parts 2–3 |
| Design source | Stitch exports (74 files) | Primary visual authority |
| Fonts | Inter 400/500/600/700 bundled | Offline, no runtime font fetch |
| Glass | In-house `GlassSurface` | Reusable, measurable, no third-party effect package |

## Layers

```
lib/
  app/        composition root, router, shell
  core/       theme, glass, shared widgets, layout, utils
  features/   feature-first presentation (home, gallery, settings)
```

Rules:

- Widgets never call providers that own business data (none exist yet).
- `core/` has no feature imports.
- Features depend on `core/`, never the reverse.
- Services (Part 2+) will sit behind interfaces in `lib/services/` and be
  injected through Riverpod; no UI code will import provider SDKs directly.

## Router

- `/home`, `/gallery`, `/settings` are separate branches.
- `routerProvider` creates one router per `ProviderScope`; tests are isolated.
- Unknown locations render a real "screen does not exist" page.

## Glass strategy

`GlassSurface` is the only place that calls `BackdropFilter`.

- One blurred layer per region; the subtree is wrapped in `RepaintBoundary`.
- Three qualities: `full` (σ18), `reduced` (σ10), `off` (opaque, no blur).
- Layout is identical in every mode.
- No glass inside scrolling lists; only nav, sheets, dialogs and compact
  controls.
- Dark and light tints are defined explicitly, not derived by inversion.

## Performance rules

- No continuously running animations in Part 1.
- `AnimatedContainer` / `AnimatedSwitcher` durations ≤ 220–280 ms.
- Static skeletons only.
- Images are never fetched in Part 1; `ScThumbnailCard` accepts an
  `ImageProvider` and otherwise renders a placeholder.
- Text scale clamped to 1.0–1.3 to protect compact layouts.

## Testing

- Unit: palette/themes, glass sigma.
- Widget: glass fallback, nav interaction, shell tab switching + state
  retention, responsive widths 320–900 dp, 1.3× text scale.
- CI (GitHub Actions): `flutter analyze`, `flutter test`, release APK.

## Out of scope (deliberate)

Firebase, Supabase, project data, uploads, AI, editor, archive, profile,
settings actions. No stubs or fake services were added for them.
