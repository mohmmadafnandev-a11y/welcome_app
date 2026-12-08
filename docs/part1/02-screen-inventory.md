# Screen inventory

Source: `StillCraft-screens/` — 74 exported Stitch entries, 73 with
`preview.png` + `index.html` (entry 17 is a stale unfinished render).
62 unique titles. Files are preserved byte-for-byte; baseline hashes are in
`design-baseline.sha256`.

## Maps to 19 functional destinations

| # | Destination | Designs (export #) |
|---|---|---|
| 1 | Splash | 11 |
| 2 | Login | 12 |
| 3 | Create account | 13 |
| 4 | Email verification | 14 |
| 5 | Forgot password | 15 |
| 6 | New password | 16 |
| 7 | Terms acceptance | 18 |
| 8 | Home | 1, 6, 27, 57 (light), 64 (dark), 74 (audited) |
| 9 | Empty home | 26, 68 |
| 10 | Create thumbnail | 2, 9, 28 |
| 11 | Add reference | 25 |
| 12 | Gallery | 3, 8, 19, 33, 73 (audited) |
| 13 | Project details | 31 |
| 14 | Thumbnail editor | 5, 7, 29, 62 (light) |
| 15 | Archive | 41; empty 43, 71 |
| 16 | Profile | 20, 39 |
| 17 | Settings | 4, 10, 38, 60 (light) |
| 18 | Appearance | 37 |
| 19 | Legal | 40; document view 42 |

## Alternate states and overlays (not separate destinations)

- Loading: 58 home, 59 image, 61 gallery
- Upload: 66 in progress, 63 failure
- Generation: 24 progress, 23 home failure, 65 failure state
- Network: 67
- Empty: 69 generated gallery, 70 uploaded gallery, 43/71 archive
- Success: 72 saved
- Editing: 30 region selection, 34 replacement image, 32 before/after,
  35 applying, 36 result, 21 AI prompt editor
- Export: 22 export screen, 47 export sheet
- Dialogs/sheets: 44 duplicate, 45 delete, 46 sign out, 51 archive confirm,
  49 context menu
- Components: 48 glass nav dark, 50 glass nav light
- Responsive: 53 compact, 54 large phone, 55 tablet home, 56 tablet editor
- Interaction: 52 keyboard & form

## Duplicates

- Gallery ×4, Home ×3, Thumbnail Editor ×3, Settings ×3
- Empty Home ×2, Empty Archive ×2, Create Project ×2

Duplicates are historical iterations. The **Final Audited** exports (73, 74)
are the visual tie-breakers; the Part 1 implementation follows their spacing,
nav and typography.

## Part 1 implementation status

Only the shell (Home, Gallery, Settings) is implemented, with truthful empty
states. Every other destination is intentionally **not routed** yet to avoid
dead buttons.
