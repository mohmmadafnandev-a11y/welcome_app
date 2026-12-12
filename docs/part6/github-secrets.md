# GitHub Actions and repository secrets

Workflow: `.github/workflows/android.yml` (analyze → test → release APK → upload).

## Behaviour without secrets

If the backend secrets are not configured, CI still runs analysis, tests and the
release build. The APK has no live backend configuration and opens the
configuration-required screen. This is intentional: the build proves the code
compiles without pretending a backend is connected.

## Behaviour with secrets

When all required secrets exist, CI writes `dart_defines.json` (never printed or
uploaded) and builds with:

```bash
flutter build apk --release --dart-define-from-file=dart_defines.json
```

Values are passed through the step `env:` block; the shell prints only the number
of keys written. Run logs never echo credentials.

## Secrets to add

Repository → **Settings → Secrets and variables → Actions → New repository
secret**:

| Secret | Required for | Where to get it |
| --- | --- | --- |
| `FIREBASE_API_KEY` | configured APK | Firebase project settings → Android app |
| `FIREBASE_APP_ID` | configured APK | Same |
| `FIREBASE_MESSAGING_SENDER_ID` | configured APK | Same |
| `FIREBASE_PROJECT_ID` | configured APK | Same |
| `SUPABASE_URL` | configured APK | Supabase Project settings → API |
| `SUPABASE_ANON_KEY` | configured APK | Supabase Project settings → API |
| `FIREBASE_STORAGE_BUCKET` | optional | Firebase project settings |
| `GOOGLE_WEB_CLIENT_ID` | Google sign-in | Google Cloud OAuth Web client |

Do **not** add:

- `SUPABASE_SERVICE_ROLE_KEY`
- `OPENROUTER_API_KEY`
- `SILICONFLOW_API_KEY`
- Firebase service-account JSON
- keystore passwords

Those belong only in Supabase secrets or local secure storage. The APK must
never contain them.

Settings → Secrets are write-only; you cannot read them back. If a value is
wrong, replace it.

## Artifact

The workflow uploads `app-release-apk` containing
`build/app/outputs/flutter-apk/app-release.apk`.

Download with:

```bash
gh run download <run-id> --repo <owner>/<repo> -n app-release-apk
```

## Signing caveat

The release build currently uses the debug signing config
(`android/app/build.gradle.kts`). That is fine for CI proof and internal testing
but **not** for Play distribution or Google sign-in on distributed builds.

For production:

1. Create a keystore outside the repository.
2. Add `android/key.properties` (ignored) or CI secrets for keystore base64,
   alias and passwords.
3. Configure a `release` signing config.
4. Add the release SHA-1/SHA-256 to Firebase and the Google OAuth client.

Never commit the keystore or `key.properties`.

## Workflow security rules

- No production credential is written in YAML.
- No `set -x` around secret steps.
- Secrets are not passed to pull requests from forks.
- The artifact contains only the app, not `dart_defines.json`.
- Keep Actions permissions read-only unless a later step requires more.
