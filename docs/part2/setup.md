# StillCraft — Part 2 setup

This document configures **real** authentication and profile storage. Nothing in
this repository contains Firebase or Supabase credentials. If the values below
are missing, the app shows a configuration screen and authentication stays
disabled instead of faking a session.

## 1. What the app expects

All configuration is passed as `--dart-define` build values:

| Define | Required | Where to find it |
| --- | --- | --- |
| `FIREBASE_API_KEY` | yes | Firebase console → Project settings → General → Your apps → API key |
| `FIREBASE_APP_ID` | yes | Same page → App ID (Android app, format `1:…:android:…`) |
| `FIREBASE_MESSAGING_SENDER_ID` | yes | Same page → Project number |
| `FIREBASE_PROJECT_ID` | yes | Same page → Project ID |
| `FIREBASE_STORAGE_BUCKET` | no | Same page → Storage bucket (only needed if Storage is used) |
| `GOOGLE_WEB_CLIENT_ID` | for Google | Google Cloud console → Credentials → OAuth 2.0 Client ID of type **Web application** |
| `SUPABASE_URL` | yes | Supabase dashboard → Project settings → API → Project URL |
| `SUPABASE_ANON_KEY` | yes | Same page → **Publishable key** (the anon key is the same credential; newer dashboards call it publishable) |

Email/password authentication works without `GOOGLE_WEB_CLIENT_ID`; the Google
button is disabled and labelled as not configured.

A template lives in `dart_defines.example.json` at the repository root. Copy it
outside the repository (or keep it untracked) and fill in real values:

```bash
flutter run \
  --dart-define-from-file=/absolute/path/dart_defines.json
```

For CI or local release builds use the same flag with `flutter build apk`.

## 2. Firebase project

1. Create a Firebase project and add an **Android app** with package name
   `com.stillcraft.app` (the `applicationId` in
   `android/app/build.gradle.kts`).
2. Do **not** download `google-services.json`. This project initializes
   Firebase from `FirebaseOptions` supplied at build time, so no project
   identifiers are committed and no Google Services Gradle plugin is required.
3. In **Authentication → Sign-in method**, enable:
   - Email/Password
   - Google
4. In **Authentication → Templates**, review the verification email. The app
   uses Firebase's built-in verification link; it does not implement a custom
   OTP or send email itself.
5. Add signing fingerprints for Google sign-in:
   - Debug: `cd android && ./gradlew signingReport`, copy the debug SHA-1 and
     SHA-256 into **Project settings → Your apps → Add fingerprint**.
   - Release: add the SHA-1/SHA-256 of the keystore that actually signs the
     distributed APK/AAB.
6. Copy the Web client ID shown by Firebase (Authentication → Google → Web SDK
   configuration) into `GOOGLE_WEB_CLIENT_ID`. This is passed to
   `GoogleSignIn.instance.initialize(serverClientId: …)`.

Notes:

- Firebase email verification links require the Firebase project's default
  authorized domains. Keep the default `*.firebaseapp.com` domain, or add your
  own action-link domain in **Authentication → Templates → Edit**.
- The GitHub Actions APK is signed with an ephemeral debug keystore. It proves
  the release build compiles, but it is **not** a build that can complete Google
  sign-in; Google requires the SHA-1 of the signing key registered in Firebase.
- Email/password sign-in works in any build that has the Firebase values above.

## 3. Supabase project and Firebase third-party auth

Firebase is the only authentication authority. Supabase stores app data and
must not implement a second login. The app authenticates Supabase requests with
the current Firebase ID token:

```dart
await Supabase.initialize(
  url: environment.supabaseUrl,
  publishableKey: environment.supabaseKey,
  accessToken: _firebaseIdToken, // FirebaseAuth.currentUser?.getIdToken()
);
```

Do not put a Supabase service-role key in the Flutter app. The only key shipped
is the publishable/anon key.

### 3.1 Enable Firebase as a third-party provider

1. Open Supabase dashboard → **Authentication → Third-Party Auth**.
2. Add a **Firebase** integration and enter the Firebase **Project ID**.
3. Assign the custom claim `role: "authenticated"` to users. Supabase uses this
   claim to execute queries as the `authenticated` Postgres role. Without it,
   requests run as `anon` and the policies below deny access.
   - Preferred: a **blocking function** (`beforeUserCreated` and
     `beforeUserSignedIn`) that returns
     `customClaims: { role: 'authenticated' }`. Blocking functions require
     Firebase Authentication with Identity Platform.
   - Alternative: an `onCreate` Cloud Function plus a one-off admin-SDK script
     that sets the claim on existing users. The first ID token issued directly
     after sign-up may not contain the claim until it is refreshed.

Supabase documents the same integration at
`https://supabase.com/docs/guides/auth/third-party/firebase-auth`.

### 3.2 Create the profiles table and RLS

Run `docs/part2/supabase_profiles.sql` in the Supabase SQL editor (or a
migration). It creates:

- `public.profiles` keyed by the Firebase UID (`text`, not `uuid`).
- RLS enabled and forced.
- Policies that compare `firebase_uid` with `auth.jwt()->>'sub'`, so a client
  cannot read or write another user's row even if it supplies a different UID
  in the request body.
- Column privileges limited to the columns the app uses.

The Flutter client never sends a trusted UID for authorization. The insert
payload includes `firebase_uid`, but the database rejects it unless it matches
the signed JWT's `sub` claim. `acceptTerms` uses the same server-side check.

### 3.3 What is stored

| Column | Written by | Notes |
| --- | --- | --- |
| `firebase_uid` | client insert | Primary key; must equal JWT `sub` |
| `full_name` | client insert | Display name at registration, fallback is the email local part |
| `email` | client | Mirrored from Firebase |
| `provider` | client | `password` or `google.com` |
| `email_verified` | client | Mirrored from Firebase after verification |
| `terms_accepted` | client | Set only by the acceptance action |
| `terms_version` | client | Current app legal version (`1.0`) |
| `terms_accepted_at` | client | UTC timestamp |
| `created_at` | database | `now()` |

`email_verified` and `email` are display metadata. Authorization never relies on
them; it relies only on the verified JWT subject.

## 4. Local checks

```bash
flutter pub get
flutter analyze
flutter test
```

Tests never need real credentials. They override the environment and the auth
and profile services with fakes (`test/support/fakes.dart`).

To run the app with real backends:

```bash
flutter run --dart-define-from-file=/absolute/path/dart_defines.json
```

Expected states:

| Situation | Screen |
| --- | --- |
| Missing Firebase/Supabase defines | Configuration required (`/setup`) |
| Session still loading | Splash |
| No Firebase session | Login |
| Signed in, email not verified | Verify email |
| Verified, terms not accepted | Terms gate |
| Verified and accepted | Three-tab app shell |
| Profile query blocked or offline | Authentication error with retry/sign out |

## 5. Google Cloud OAuth details

For `google_sign_in` 7.x on Android:

1. The OAuth **Web application** client is the `serverClientId`. It is not the
   Android client ID.
2. The Android OAuth client (auto-created by Firebase when you add the SHA-1)
   binds the app package name and signing fingerprint.
3. If you rotate signing keys or add Play App Signing, add the new SHA-1/SHA-256
   fingerprints to Firebase. Google sign-in fails silently or with a
   `GoogleSignInException` until the fingerprint matches.
4. No client secret belongs in the app.

## 6. Remember me behaviour (Android limitation)

Firebase persists sessions locally on Android. The app stores the "Remember me"
choice in `SharedPreferences` (`stillcraft.remember_me`):

- Checked (default): the session survives app restarts.
- Unchecked: on the next launch the app signs the persisted Firebase session
  out and asks for credentials again. The current session remains valid until
  the app is restarted.

There is no mobile Firebase API to disable local persistence before sign-in; a
token-only custom session would contradict "Firebase is the only auth
authority". This limitation is deliberate and documented rather than hidden.
