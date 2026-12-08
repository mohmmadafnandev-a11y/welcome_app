# StillCraft — Part 2 implementation notes

Part 2 adds authentication, onboarding and account screens without changing the
Part 1 design system, Liquid Glass components, theme tokens or three-tab shell.

## Authority split

| Concern | Authority |
| --- | --- |
| Identity, passwords, Google identity, email verification | Firebase Authentication |
| Session persistence | Firebase Authentication |
| App profile, legal acceptance | Supabase Postgres (`public.profiles`) |
| Authorization | Supabase RLS using the verified Firebase JWT `sub` |

There is no second login system. Supabase never creates a user; it receives the
current Firebase ID token through `Supabase.initialize(accessToken: …)` and uses
it for every PostgREST request. No service-role key exists in the Flutter app.

The client sends `firebase_uid` when creating a profile, but that value is not
trusted: the insert and update policies require
`firebase_uid = auth.jwt()->>'sub'`. A modified request cannot write another
user's row.

## Auth state machine

`lib/features/auth/application/auth_flow.dart` derives a single
`AuthFlowState`:

```text
setupRequired -> loading -> signedOut -> unverified -> needsTerms -> ready
                          \-> error
```

`authFlowProvider` is a pure function of:

- `appEnvironmentProvider` readiness,
- `authStateProvider` (Firebase `userChanges()`),
- `sessionProfileProvider` (Supabase profile, only for verified users).

The profile future runs `ensureProfile`, which is idempotent on the primary key
and re-syncs `email`/`email_verified` with Firebase when they differ. Profile
failures surface as an error stage with retry/sign-out instead of a blank app.

## Routing

`authRedirect(state, location)` is a pure function exported for tests. The
router refresh listenable only fires when the stage changes, so profile refresh
does not reset navigation.

| Stage | Allowed | Otherwise |
| --- | --- | --- |
| `setupRequired` | `/setup` | redirect to `/setup` |
| `loading` | splash (or current app route if a user is already known) | `/splash` |
| `signedOut` | login, register, forgot password | `/login` |
| `unverified` | `/verify-email` | `/verify-email` |
| `needsTerms` | `/terms`, `/legal/*` | `/terms` |
| `ready` | app routes, legal, profile, appearance | onboarding routes → `/home` |
| `error` | `/auth-error` | `/auth-error` |

## Flow details

**Registration** creates the Firebase user, sets the display name, sends the
Firebase verification email, writes the remember-me preference and attempts a
profile row. Failure to write the profile does not fail registration; the row is
retried after verification and on every session restore.

**Verification** uses Firebase's built-in email link. The app never asks for a
6-digit code and never sends mail itself. "I've verified my email" calls
`user.reload()` and invalidates the auth stream so the verified state is read
from Firebase. Resend has a 60-second cooldown.

**Google sign-in** uses the `google_sign_in` 7.x singleton API with the Web
client ID as `serverClientId`, then exchanges the Google ID token for a Firebase
credential. Missing OAuth configuration disables the button and explains why.

**Password reset** sends Firebase's built-in reset email. The user completes the
new password on Firebase's hosted action page, so the Stitch "new password"
screen is intentionally not reimplemented in-app. Unknown addresses receive the
same success state as registered ones.

**Terms gate** appears after verification and before the app shell for profiles
without an accepted terms version. Acceptance writes `terms_accepted`,
`terms_version` (`1.0`) and a UTC `terms_accepted_at`. The acceptance is a
client assertion stored server-side; it is not security-critical, but it is
auditable. The legal copy is explicitly marked as a draft pending legal review.

**Sign out** is available from Settings, the profile screen, the terms screen,
the verification screen and the auth error screen. It signs out of Google when
initialized, then Firebase, and the shell is replaced by the login route.

**Remember me** is a stored preference. See `docs/part2/setup.md` for the
Android persistence limitation and why the app signs out a persisted session at
launch when the preference is off.

## Error handling

- Provider errors never reach the UI raw. `AuthFailure.fromFirebase` maps known
  Firebase codes; unknown codes become a generic retry message.
- Invalid credentials use one message for both unknown email and wrong password
  so account existence is not disclosed.
- Password reset returns success for unknown addresses for the same reason.
- Supabase/PostgREST errors are mapped to `ProfileFailure` without exposing SQL
  or policy details.

## Structure

```text
lib/
  app/
    bootstrap.dart            Firebase + Supabase init, remember-me launch check
    router/app_router.dart    redirect policy and route table
  core/config/
    app_environment.dart      dart-define parsing and readiness
    failures.dart             auth/profile failure mapping
    remember_me.dart          SharedPreferences flag
  services/
    auth/                     AuthService interface + Firebase implementation
    profile/                  ProfileService interface + Supabase implementation
  features/
    auth/                     flow state machine, screens, validators, widgets
    legal/                    draft terms/privacy content and viewer
    profile/                  account screen
    settings/                 settings and appearance screens
```

Part 1's deleted `home_shell_screen.dart` and `settings_shell_screen.dart` were
replaced by the real Home, Settings and Profile screens. `gallery_shell_screen`
is unchanged and remains the Part 1 placeholder for the future gallery.

## Deliberately not included

- No account deletion, email change, password change or profile editing. These
  need recent-login reauthentication and are outside the approved Part 2 scope.
- No custom email service, OTP, SMTP or magic-link implementation.
- No service-role Supabase key, no client-trusted UID, no RLS bypass.
- No Phase 3–5 features (projects, uploads, generation, editing, archive).
