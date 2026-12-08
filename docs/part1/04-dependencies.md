# Dependencies (Part 1)

## Runtime

| Package | Constraint | Resolved | Purpose |
|---|---|---|---|
| `flutter` | SDK | 3.47.2 | Framework |
| `flutter_riverpod` | `^3.5.0` | 3.5.0 | Only state management |
| `go_router` | `^18.2.0` | 18.2.0 | Only routing |
| `cupertino_icons` | `^1.0.8` | 1.0.8 | Existing icon font |

Transitive (via Riverpod): `riverpod`, `state_notifier`, `meta`, `uuid`,
`logging`.

## Dev

| Package | Constraint | Purpose |
|---|---|---|
| `flutter_test` | SDK | Unit/widget tests |
| `flutter_lints` | `^6.0.0` | Lints |

## Assets

- `assets/fonts/Inter-{Regular,Medium,SemiBold,Bold}.ttf` — SIL Open Font
  License 1.1, bundled (no `google_fonts` dependency, no runtime download).

## Explicitly absent

Firebase, Supabase, HTTP clients, image pickers, cached images, secure storage,
animation/glass packages. They are introduced only in the phase that uses them.

## Security

No API keys, tokens, `.env` files or service-role credentials exist in the
project. CI contains no secrets.
