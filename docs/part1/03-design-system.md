# Design system (Part 1)

All tokens are extracted from the supplied Stitch exports (Tailwind configs and
rendered screens), not invented.

## Colour — dark

| Token | Hex |
|---|---|
| canvas | `#131315` |
| surfaceLowest | `#0E0E10` |
| surfaceLow | `#1B1B1D` |
| surface | `#201F21` |
| surfaceHigh | `#2A2A2C` |
| surfaceHighest | `#353437` |
| outline | `#8E9192` |
| outlineVariant | `#444748` |
| onSurface | `#E5E1E4` |
| onSurfaceVariant | `#C4C7C8` |
| primary / onPrimary | `#FFFFFF` / `#2F3131` |
| error / onError | `#FFB4AB` / `#690005` |

## Colour — light

| Token | Hex |
|---|---|
| canvas | `#F9F9F7` |
| surfaceLowest | `#FFFFFF` |
| surfaceLow | `#F4F4F2` |
| surface | `#FFFFFF` |
| surfaceHigh | `#E8E8E6` |
| surfaceHighest | `#E2E3E1` |
| outline | `#77767B` |
| outlineVariant | `#C8C5CB` |
| onSurface | `#1A1C1B` |
| onSurfaceVariant | `#47464B` |
| primary / onPrimary | `#000000` / `#FFFFFF` |
| error / onError | `#BA1A1A` / `#FFFFFF` |

Implemented as `ScColors extends ThemeExtension<ScColors>` with explicit
`lerp`, so theme transitions are real rather than inverted colours.

## Typography

Inter (bundled):

- display 40/48 700, headline 28/34 600, title 20/26 600
- titleSmall 14/20 600, body 16/24 400, bodySmall 12/16 400
- labels 14/18 600, 12/16 500, 11/14 500

All numeric styles pass through `AppTypography.tabular` for tabular figures.

## Spacing, radii, borders

- Spacing: 4, 8, 12, 16, 24, 32, 48; nav clearance 136.
- Radii: 8 (inputs/cards), 12, 16, 24, pill.
- Borders: 1 dp hairline at 40–60% `outlineVariant`.
- Elevation: none except glass material itself.

## Liquid Glass

Single reusable primitive (`GlassSurface`):

- blur σ 18 (full) / 10 (reduced) / none (off)
- translucent tint: dark `#1B1B1D` at 70% + `#0E0E10` at 54%
- light: white at 70% + `#F4F4F2` at 54%
- top-left specular highlight 16%, hairline border 14%
- clipped to continuous radii, isolated in `RepaintBoundary`

Uses: floating nav, sheets, dialogs, segmented control. Never on project
cards, forms, or list content.

## Components built in Part 1

Buttons: primary, secondary, icon.
Inputs: text, multiline, search.
Selection: segmented control.
Surfaces: card, section header.
Media: 16:9 thumbnail card, reference tile.
States: empty, static skeleton, inline error with real retry.
Layout: responsive page, breakpoints, safe areas.
Glass: surface, nav bar, sheet, dialog.

## Rules

- No gradients outside glass highlights.
- No neon, glow, sparkles, emojis or giant icons.
- Images are the visual focus; chrome stays quiet.
- Light and dark are both first-class; every component is checked in both.
