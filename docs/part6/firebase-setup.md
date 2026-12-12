# Firebase setup (authentication only)

Firebase is the only identity provider. Supabase never creates or authenticates
users; it accepts the Firebase ID token.

## 1. Create the project and Android app

1. Create a Firebase project.
2. Add an **Android app** with package name `com.stillcraft.app` (matches
   `applicationId` in `android/app/build.gradle.kts`).
3. Copy the project values into `dart_defines.json`:
   `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`,
   `FIREBASE_PROJECT_ID`.
4. Do **not** commit `google-services.json`. This project passes
   `FirebaseOptions` at build time, so the Google Services Gradle plugin and the
   JSON file are not required. If you later prefer the JSON file, add the plugin
   deliberately and keep the file ignored (already covered by `.gitignore`).

## 2. Enable sign-in methods

Firebase console → **Authentication → Sign-in method**:

- **Email/Password** — required.
- **Google** — required for Continue with Google.

Under **Authentication → Templates**, keep the default verification email or
customise the copy. The app uses Firebase's built-in verification link; it does
not implement OTP or send mail itself.

## 3. Email verification and profile creation

The app enforces this order:

```
register → send Firebase verification email → unverified screen
        → user verifies → reload → profile row created/synced → terms → app
```

`sessionProfileProvider` refuses to create a profile until
`emailVerified == true`. After verification, `reloadUser()` reloads the Firebase
user and force-refreshes the ID token.

## 4. Google sign-in on Android

`google_sign_in` 7.x uses the **Web application** OAuth client as
`serverClientId`. The Android OAuth client binds the package name and signing
certificate.

1. Get the signing fingerprints:

   ```powershell
   cd android
   .\gradlew signingReport
   ```

   For the CI/debug build this is the debug keystore. For a distributed build,
   use the keystore that actually signs the APK/AAB (including Play App Signing).
2. Firebase console → Project settings → Your apps → Android app → **Add
   fingerprint**: add SHA-1 **and** SHA-256 for every signing key you use.
3. Google Cloud console → Credentials → create/verify the **Web application**
   OAuth client (auto-created by Firebase). Copy its client ID to
   `GOOGLE_WEB_CLIENT_ID`.
4. Do not put the client secret in the app. No secret is needed.

Common failures:

| Symptom | Cause |
| --- | --- |
| `ApiException: 10` / developer error | SHA-1 not registered for this package/signing key |
| Google sheet opens then cancels | User cancelled, or OAuth client misconfigured |
| `Google did not return an identity token` | Wrong `serverClientId` (Android ID used instead of Web ID) |
| Works locally, fails on CI APK | CI APK is debug-signed; its SHA-1 is not registered |

The app force-refreshes the Firebase token after Google sign-in.

## 5. Password reset

`sendPasswordResetEmail` uses Firebase's hosted action page. Unknown addresses
return the same success state, so account existence is not disclosed. Do not add
a custom reset backend.

## 6. Required Supabase custom claim (`role: authenticated`)

Supabase third-party auth inspects the `role` claim to choose the Postgres role.
Firebase ID tokens do **not** contain it by default. Without it, Supabase runs as
`anon`, and every RLS policy that says `to authenticated` denies access.

Pick one:

### Option A — blocking functions (recommended, requires Identity Platform)

`firebase/functions/index.js` contains:

```js
beforeUserCreated(() => ({ customClaims: { role: "authenticated" } }))
beforeUserSignedIn(() => ({ customClaims: { role: "authenticated" } }))
```

Requirements: Firebase Authentication with Identity Platform (Blaze plan).

```bash
cd firebase/functions
npm install
cd ../..
firebase login
firebase use YOUR_FIREBASE_PROJECT_ID
firebase deploy --only functions
```

`firebase.json` points at `firebase/functions` and Node 20. `.firebaserc` is
ignored; use `firebase use` or create it locally.

### Option B — admin script for existing users

If Identity Platform is unavailable, new users will not get the claim
synchronously. Use the onCreate approach only if you accept a short delay, then
run the backfill:

```powershell
cd scripts/firebase-claims
npm install
$env:FIREBASE_SERVICE_ACCOUNT = "C:\secure\service-account.json"
npm run dry-run
npm run apply
```

The script merges `{ role: "authenticated" }` into existing claims and never
prints credential values. The service-account JSON is ignored by Git. The app
force-refreshes the token after sign-in so the claim is picked up; users created
before the claim was set may need one relaunch/sign-in.

### Verify the claim

Decode a fresh ID token at <https://jwt.io> (or use a Firebase debug log) and
confirm:

```json
{ "sub": "<firebase-uid>", "role": "authenticated", "email_verified": true }
```

Do not paste production tokens into third-party sites; use only a test account.

## 7. Where Firebase values are used

| Value | Used by |
| --- | --- |
| `FIREBASE_*` | `Firebase.initializeApp` in `lib/app/bootstrap.dart` |
| `GOOGLE_WEB_CLIENT_ID` | `GoogleSignIn.instance.initialize(serverClientId:)` |
| Firebase ID token | `Supabase.initialize(accessToken:)` |

No Firebase private key or admin credential is ever shipped in the app.
