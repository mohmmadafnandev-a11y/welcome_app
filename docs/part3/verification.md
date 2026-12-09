# StillCraft — Part 3 verification

## Scope

Part 3 was verified locally with Flutter 3.47.2 / Dart 3.13.2 on Windows.
The suite uses **mocked** auth, profile, project repository and image picker.
No Firebase or Supabase request is made. Real-backend checks require credentials
and are listed in `docs/part3/setup.md` section 7; they were **not** executed in
this environment.

## Commands

```bash
cd welcome_app
dart format lib test
flutter analyze
flutter test
```

## Results

| Check | Result |
| --- | --- |
| `flutter analyze` | **No issues found** |
| `flutter test` | **104 tests passed** |
| Credentials required for tests | **None** |
| Network used by tests | **None** |

The previous 53 Part 1/2 tests still pass, including auth routing, terms gate,
shell tab state, theme, glass fallback and responsive checks.

## New Part 3 tests

| File | Coverage |
| --- | --- |
| `test/projects/project_domain_test.dart` | Row parsing/fallbacks, ownership, gallery kind fallback, keywords, content/qty validation, MIME + extension canonicalization, size limits, magic bytes |
| `test/projects/project_repository_test.dart` | Idempotent create, upload staging/validation, gallery kind separation and owner filtering, duplicate copying, archive/restore, delete cleanup, cover repair, category rules, provider actions, unavailable backend |
| `test/projects/home_projects_test.dart` | Persisted grid, count label, details navigation, empty state, FAB route, error state, long-press menu |
| `test/projects/gallery_test.dart` | Generated/uploaded isolation, category labels, both empty states, backend error + retry |
| `test/projects/create_flow_test.dart` | Empty-submit guard, keyword add/remove, preferences persistence, upload only on submit, double-tap safety, picker failure, unsupported file, failed upload + retry |
| `test/projects/project_details_test.dart` | Stored fields/references, archive confirmation, delete confirmation via menu, edit persistence |
| `test/projects/projects_responsive_test.dart` | 320/360/393/430/900 dp at 1.3× text, details and create form overflow checks |

## Behaviour verified without a backend

- A missing configuration produces `Project storage is not configured for this
  build`; no in-memory projects are substituted.
- Creating with no title, keyword, description or reference is blocked locally.
- References are not uploaded when picked; upload starts only on submit.
- A failed upload keeps the saved project and retry uses the same image id.
- Duplicate taps during submit produce one project.
- Archiving removes a project from Home and keeps it in Archive.
- Deleting requires confirmation and removes the row and its images.
- Gallery filters by `kind` at the data source; uploaded images never appear
  under Generated.
- Layouts render without overflow from 320 dp to 900 dp at 1.3× text scale.

## Not verified (requires real infrastructure)

- Supabase RLS policies and composite FKs applied to a live database.
- Bucket privacy, signed URL expiry and storage policy denial.
- Actual uploads/downloads, HEIC handling on a device, and Android picker
  permission flows.
- Google sign-in and Firebase token refresh (Part 2 limitation).
- Multi-device consistency and server-side duplicate/delete rollback.
- Visual inspection of glass blur on a physical device; widget tests cover
  layout and fallbacks only.

## CI

GitHub Actions workflow **Build APK** (`android.yml`) on `main`:

| Item | Value |
| --- | --- |
| Run | [#48359018456](https://github.com/mohmmadafnandev-a11y/welcome_app/actions/runs/48359018456) |
| Commit | `6e16571` |
| Started / finished | 2026-12-09 17:13:46Z → 17:20:43Z |
| Conclusion | **success** |
| Analyze | success |
| Test | success |
| Build release APK | success |
| Upload APK | success |

CI uses no repository secrets and needs no Firebase/Supabase credentials. The
APK is signed with an ephemeral debug keystore and is a compile artifact, not a
production-signed release.

## Useful failure paths tested

- `ProjectFailure` mapping is exercised through fakes; raw exceptions are never
  shown by widgets.
- Retry after a failed gallery fetch re-queries the repository.
- Retry after a failed reference upload completes the project.
- Destructive confirmation dialogs stay open and show an error if the action
  fails.
