# StillCraft visual asset library

Prepared as a standalone asset task. No architecture, authentication, billing,
database or generation logic was changed, and no demonstration content is ever
written to Supabase.

## Source masters (not bundled)

| File | Purpose |
| --- | --- |
| `brand/source/icon_master.png` | Supplied 1024×1024 launcher artwork (white mark on graphite) |
| `brand/source/brandmark_master.png` | Supplied 1024×1024 lockup on textured paper |
| `brand/svg/stillcraft_mark.svg` | Vector mark, `currentColor`, 57 px strokes, 1024 viewBox |
| `brand/svg/stillcraft_wordmark.svg` | Vector wordmark, Inter SemiBold 600, tracking −4 |
| `thumbnails/` | Eight supplied showcase originals (1344×756, untouched) |

The mark SVG is the geometry source. PNG exports are generated from the master
raster so the launcher artwork stays pixel-faithful to what was supplied.

## Bundled brand assets (`assets/brand/`)

| File | Size | Notes |
| --- | --- | --- |
| `icon_1024.png` | 85 KB | Final launcher artwork, opaque graphite |
| `mark_white_1024.png` | 23 KB | Transparent, white; tinted at runtime |
| `mark_dark_1024.png` | 23 KB | Transparent, graphite `#111111` |
| `wordmark_white.png` | 10 KB | Transparent, 683×132 |
| `wordmark_dark.png` | 10 KB | Transparent, 683×132 |

In-app use: `ScBrandMark` (splash, auth, headers) and the Settings → About card.

## Android launcher

| Asset | Sizes |
| --- | --- |
| `mipmap-*/ic_launcher.png` | 48, 72, 96, 144, 192 |
| `mipmap-*/ic_launcher_foreground.png` | 108, 162, 216, 324, 432 (transparent, mark at 56 %) |
| `drawable-nodpi/ic_launcher_monochrome.png` | 432, transparent white |
| `mipmap-anydpi-v26/ic_launcher.xml` | Adaptive icon, background `#131315` |
| `mipmap-anydpi-v26/ic_launcher_round.xml` | Round variant |
| `drawable-nodpi/splash_mark.png` | 512, transparent white |

`AndroidManifest.xml` declares both `android:icon` and `android:roundIcon`.
`values-v31` / `values-night-v31` provide the Android 12+ splash attributes;
`drawable(-v21)/launch_background.xml` centre the mark on the graphite canvas.

## Showcase library (`assets/samples/showcase/`)

The eight supplied originals, imported at 1280×720, JPEG q84. Labels describe
what each image actually shows; none is mislabelled.

| File | Style shown | Size |
| --- | --- | --- |
| `comparison.jpg` | $1 vs $100,000 comparison | 208 KB |
| `mystery.jpg` | "He never came back" mystery | 153 KB |
| `growth.jpg` | "More clicks instantly" growth | 141 KB |
| `gaming-reaction.jpg` | "Too loud?!" reaction | 149 KB |
| `science.jpg` | "Impossible?" explainer | 150 KB |
| `gaming-comparison.jpg` | "Same result?!" comparison | 200 KB |
| `tech-review.jpg` | "Don't buy it yet" tech review | 100 KB |
| `finance.jpg` | "$40B lie" finance exposé | 160 KB |

## Reference plates (`assets/samples/references/`)

Procedurally rendered by `scripts/build_sample_art.py` (the image-generation
model was unavailable, so these are illustration, not photography).

| File | Subject | Size |
| --- | --- | --- |
| `character.jpg` | Character silhouette portrait, 1024×1024 | 71 KB |
| `background.jpg` | Empty layered ridge plate, 1536×864 | 83 KB |
| `object.jpg` | Compass object study, 1024×1024 | 96 KB |
| `environment.jpg` | Observatory dome interior, 1536×864 | 134 KB |

## Integration

- **Gallery empty state** shows the eight supplied examples under the heading
  "Example thumbnails", each with a visible **Sample** badge and the copy
  "Illustrative artwork bundled with StillCraft. It is not part of your account."
  The tiles are static images — no taps, no fake projects, no database writes.
- **Settings → About** shows the mark, wordmark and tagline.
- **Style picker** uses the five genuinely matching showcase images as previews;
  see the table below.
- **Splash** (native and in-app) uses the mark.
- **App icon** uses the supplied launcher artwork.
- Reference plates are prepared but intentionally not surfaced in the editor,
  where artwork would compete with the user's own uploads.

## Verification

| Check | Result |
| --- | --- |
| Brand PNG transparency | White/dark marks and wordmarks have alpha channels |
| Launcher foreground/monochrome transparency | RGBA, verified |
| Showcase aspect ratio | 8/8 at 16:9 (1280×720) |
| Reference ratios | 2 square (1024²), 2 landscape (16:9) |
| Launcher densities | mdpi–xxxhdpi present, 48–192 px |
| Adaptive icon safe zone | Mark occupies 56 % of the 108 dp canvas |
| Light/dark | Mark is tinted from `onSurface`; assets are neutral |
| Total bundled sample size | ≈ 1.56 MB |
| Broken references | `flutter analyze` clean; no missing-asset exceptions in tests |
| Tests | `flutter test` — 213 passed |
| Analyzer | `flutter analyze` — no issues |

### Style previews in the picker

Only the supplied showcase images that genuinely match a style are used as
previews; every other style shows a native icon instead of a misleading image.

| Style | Preview asset |
| --- | --- |
| Cinematic | `finance.jpg` |
| Photorealistic | `tech-review.jpg` |
| Dark & Moody | `mystery.jpg` |
| Bright & Playful | `growth.jpg` |
| Gaming | `gaming-reaction.jpg` |

All other styles use `ThumbnailStyle.icon`. See
[`docs/part8/style-engine.md`](../part8/style-engine.md) for the full engine.

## Rebuilding

```
python scripts/build_brand_assets.py    # icons, marks, splash
python scripts/import_showcase.py       # supplied eight thumbnails
python scripts/build_sample_art.py      # reference plates only
```
