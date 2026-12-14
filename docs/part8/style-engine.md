# StillCraft 24-style thumbnail engine

Source of truth: `StillCraft_24_Thumbnail_Styles_Reference.pdf` (3 pages). The
24 style names, categories and definitions are reproduced without renaming or
simplification.

## The 24 styles

| # | id | Name | Category |
| --- | --- | --- | --- |
| 1 | `documentary` | Documentary | Realistic |
| 2 | `cinematic` | Cinematic | Realistic |
| 3 | `photorealistic` | Photorealistic | Realistic |
| 4 | `render_3d` | 3D Render | Illustrated |
| 5 | `cartoon_3d` | 3D Cartoon | Illustrated |
| 6 | `cartoon_2d` | 2D Cartoon | Illustrated |
| 7 | `anime` | Anime | Illustrated |
| 8 | `comic_book` | Comic Book | Illustrated |
| 9 | `minimalist` | Minimalist | Art direction |
| 10 | `editorial` | Editorial | Realistic |
| 11 | `luxury` | Luxury | Art direction |
| 12 | `vintage` | Vintage | Art direction |
| 13 | `retro_pop` | Retro Pop | Art direction |
| 14 | `neon_noir` | Neon Noir | Art direction |
| 15 | `fantasy` | Fantasy | Genre |
| 16 | `sci_fi` | Sci-Fi | Genre |
| 17 | `dark_moody` | Dark & Moody | Art direction |
| 18 | `bright_playful` | Bright & Playful | Art direction |
| 19 | `sports_action` | Sports Action | Genre |
| 20 | `gaming` | Gaming | Genre |
| 21 | `food_photography` | Food Photography | Realistic |
| 22 | `travel_adventure` | Travel & Adventure | Realistic |
| 23 | `infographic` | Infographic | Illustrated |
| 24 | `surreal` | Surreal | Genre |

## Selection modes

| Mode | Stored value | Behaviour |
| --- | --- | --- |
| Predefined | one of the 24 ids | Fixed style, echoed by the planner |
| Custom | `custom:<text>` | Free text (3–120 chars) guides the planner |
| Random | one of the 24 ids | Chosen in the app before generation and shown in the picker |
| AI Recommended | `ai_recommended` | Planner chooses one of the 24 and returns it as `plan.style` |

`ProjectStyle.presets` exposes exactly the 24 predefined styles; `custom` and
`aiRecommended` are selection modes, not presets.

## Storage and migrations

**No database migration is required.**

- The existing `projects.style` text column already accepts any of the 24 ids.
- Custom text is stored in the same column behind the `custom:` prefix, so old
  rows stay valid and no new column or table is introduced.
- Legacy ids written by earlier builds are read through aliases:
  `minimal → minimalist`, `realistic → photorealistic`, `cartoon → cartoon_2d`.
- `Project.fromMap` splits `custom:<text>` into `style` + `customStyleText`;
  `ProjectInput.toMap` re-joins them.

No SQL file was added or applied for this feature, and no Edge Function was
deployed. The deployed generation worker keeps the old 8-style catalogue until
the updated function is deliberately redeployed.

## Prompt path

1. The editor opens the full-screen picker and receives a `StyleSelection`.
2. `ProjectInput` persists the id (or `custom:<text>`).
3. `startGeneration` parses the stored value with `parseStyle` and
   `parseStyleDetail`, and carries `style` + `style_detail` in the job request.
4. `orchestrator.ts` sends the planner:
   - the selected id, its display name and its full definition/instruction;
   - for `ai_recommended`, the whole 24-style catalogue and an instruction to
     choose one and return it as `plan.style`;
   - for `custom`, the creator's exact free text.
5. `prompt.ts` validates `plan.style` against the 24 ids and builds the final
   image prompt with `styleInstruction(style, styleDetail)` — so the visual
   instruction, not just the style name, reaches the image model.
6. When the creator picked AI Recommended, the validated `plan.style` is stored
   in the job request before per-variation prompts are generated.

## UI

- New route: `/style-picker` (`StylePickerScreen`).
- Entry point: `StyleSummaryField` in the project editor (tap to open).
- Search by name, description or keyword; category chips for Realistic,
  Illustrated, Art direction and Genre.
- Mode chips: AI Recommended, Random, Custom.
- Custom input validates 3–120 characters before returning.
- Keyboard-safe column layout, 44 px minimum touch targets, no emojis or
  gradients; uses the existing Liquid Glass/Stitch tokens.
- Style previews are only used where a supplied showcase image genuinely
  matches that style; all other styles use a native icon.

## Key files

| File | Role |
| --- | --- |
| `lib/features/generation/domain/thumbnail_style.dart` | 24 styles, categories, search |
| `lib/features/generation/domain/style_selection.dart` | Selection model + custom validation |
| `lib/features/generation/presentation/style_picker_screen.dart` | Full-screen picker |
| `lib/features/projects/domain/project_preferences.dart` | Storage ids, legacy aliases, custom encoding |
| `lib/app/router/app_router.dart` | `/style-picker` route |
| `supabase/functions/_shared/capabilities.ts` | Server catalogue, instructions, parsing |
| `supabase/functions/_shared/orchestrator.ts` | Planner prompt with style detail/catalogue |
| `supabase/functions/_shared/prompt.ts` | Final image prompt style injection |
| `supabase/functions/_shared/job-runner.ts` | Carries style + detail through the job |

## Verification

| Check | Result |
| --- | --- |
| `flutter analyze` | No issues |
| `flutter test` | 213 passed |
| Style domain tests | 24 ids/names/categories, search, previews |
| Picker widget tests | preset, category filter, custom validation, random, AI, 320 dp dark |
| Persistence tests | 24 round-trips, custom round-trip, legacy aliases, truncation |
| `deno check` (backend) | Clean |
| `deno test` (backend) | 41 passed, 5 failed — all 5 also fail at the previous commit (verified against a clean `HEAD` export); none touch the style engine |
| Live generation | Not run: the deployed worker still has the old catalogue |
