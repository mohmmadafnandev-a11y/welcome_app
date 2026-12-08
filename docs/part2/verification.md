# StillCraft — Part 2 verification

Status vocabulary: **implemented**, **configured**, **tested**, **blocked**.

## Implemented

- Firebase email/password registration, sign-in and password reset.
- Firebase built-in email verification link with resend cooldown.
- Google sign-in through `google_sign_in` 7.2.0 and a Firebase credential.
- Session restore through Firebase, with a remembered-session preference.
- Profile bootstrap in Supabase with RLS-aligned access and terms acceptance.
- Routing gates for setup, loading, signed out, unverified, terms, ready and
  session errors.
- Account screen, settings screen, appearance screen, legal viewer.
- Sign out from every signed-in surface, with confirmation dialog.
- Password visibility toggles, keyboard-aware scrolling and inline validation.
- Safe error mapping that does not expose provider errors or account existence.
- Remember-me preference stored in `SharedPreferences`.
- Documentation: this folder, including the Supabase SQL and configuration
  steps.

## Tested locally (no real credentials)

Commands:

```bash
flutter analyze
flutter test
```

Result at the time of writing:

- `flutter analyze`: **No issues found.**
- `flutter test`: **53 tests passed.**

Coverage added in Part 2:

| Test file | What it proves |
| --- | --- |
| `test/auth/auth_validators_test.dart` | Email, password, confirmation and name validation |
| `test/auth/auth_failure_test.dart` | Firebase error codes map to safe user messages |
| `test/auth/auth_redirect_test.dart` | Every auth stage's redirect policy, including terms and error recovery |
| `test/auth/login_validation_test.dart` | Empty/invalid input never calls the service; valid input calls it once; backend failures render safely |
| `test/auth/register_validation_test.dart` | Password mismatch blocks registration; valid input calls the service once |
| `test/auth/verification_flow_test.dart` | Unverified users stay on verification, resend works, successful reload advances to the app |
| `test/auth/terms_flow_test.dart` | Terms gate blocks the app, acceptance persists once, then home renders |
| `test/auth/sign_out_test.dart` | Confirmed sign out returns to login; profile creation is idempotent across sessions |
| `test/auth/remember_me_test.dart` | Remember-me defaults to enabled and persists both states |
| `test/auth/login_responsive_test.dart` | Login at 320/360/393/430/tablet with the keyboard inset; primary actions remain reachable |
| `test/auth/auth_large_text_test.dart` | Register, terms and settings at 320 dp with 1.3× text scale |
| `test/routing/shell_state_test.dart` | Signed-in shell tabs and state preservation after the auth gate |
| `test/responsive/responsive_test.dart` | Signed-in app at 320–900 dp |
| `test/accessibility/text_scale_test.dart` | Signed-in home at 1.3× text scale |
| `test/widget_test.dart` | Signed-out launch lands on login with no shell |

All tests override `appEnvironmentProvider`, `authServiceProvider` and
`profileServiceProvider`; they do not contact Firebase or Supabase.

## Configuration required (not verifiable in this repository)

These are intentionally **not** claimed as working because no real project
credentials were provided:

- Live Firebase registration, sign-in, verification email delivery, password
  reset email delivery.
- Live Google OAuth consent and token exchange.
- Live Supabase connection with Firebase third-party auth.
- RLS enforcement against a real Supabase project (the SQL is written to
  enforce it, but it has not been executed here).
- Email template branding and deliverability.

Setup is documented in `setup.md`; the SQL is in `supabase_profiles.sql`. Once
credentials exist, the following must be checked on a device:

1. Register → verification email arrives → link verifies → app advances.
2. Sign out → sign in with the verified account.
3. Google sign-in on a build signed with a registered SHA-1.
4. Profile row is created once and only visible to its owner.
5. Terms acceptance persists across a restart.
6. Remember me unchecked → restart → login is required.
7. Password reset email arrives and completes.

## Device-level testing

- No Android SDK/emulator is available in this environment, so keyboard
  behaviour, safe areas, real font metrics and Google sign-in were not tested on
  a physical device.
- Responsive and text-scale behaviour is covered with widget tests at 320, 360,
  393, 412, 430, 600 and 900 dp and 1.3× text scale.
- The app clamps system text scale to 1.3× in `StillCraftApp`; larger user
  settings will render at 1.3×.

## CI

The GitHub Actions workflow runs `flutter pub get`, `flutter analyze`,
`flutter test` and `flutter build apk --release` on every push to `main`. The
workflow uses no credentials; the APK therefore starts on the configuration
screen.

Part 2 commit `7fcff79` passed all jobs (analyze, 53 tests, release APK) in
[run 48014341201](https://github.com/mohmmadafnandev-a11y/welcome_app/actions/runs/48014341201).
