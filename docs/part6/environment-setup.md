# Environment setup

StillCraft has two configuration surfaces:

1. **Flutter build values** — passed with `--dart-define` or
   `--dart-define-from-file`. Only public client values belong here.
2. **Supabase Edge Function secrets** — set with `supabase secrets set` (or a
   local `supabase/functions/.env` while serving). Server-only values belong
   here.

There is no `.env` loading in the Flutter app. `.env.example` is a reference of
every name; the app reads compile-time defines only.

## 1. Create the Flutter define file

```powershell
Copy-Item dart_defines.example.json dart_defines.json
```

`dart_defines.json` is ignored by Git. Fill it:

| Key | Required | Where to get it |
| --- | --- | --- |
| `FIREBASE_API_KEY` | yes | Firebase console → Project settings → General → Your apps → API key |
| `FIREBASE_APP_ID` | yes | Same page → App ID (`1:…:android:…`) |
| `FIREBASE_MESSAGING_SENDER_ID` | yes | Same page → Project number |
| `FIREBASE_PROJECT_ID` | yes | Same page → Project ID |
| `FIREBASE_STORAGE_BUCKET` | optional | Project settings → Storage bucket; not used by the current app |
| `GOOGLE_WEB_CLIENT_ID` | for Google | Google Cloud → Credentials → OAuth client → **Web application** |
| `SUPABASE_URL` | yes | Supabase → Project settings → API → Project URL |
| `SUPABASE_ANON_KEY` | yes | Same page → anon/publishable key |

Never add these to the Flutter file:

- `SUPABASE_SERVICE_ROLE_KEY`
- `OPENROUTER_API_KEY`
- `SILICONFLOW_API_KEY`
- Firebase service-account JSON
- Android signing passwords

Validate without printing values:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/check-config.ps1
```

Run/build:

```powershell
flutter run --dart-define-from-file=dart_defines.json
flutter build apk --release --dart-define-from-file=dart_defines.json
```

## 2. Edge Function secrets

Production:

```bash
supabase secrets set \
  FIREBASE_PROJECT_ID=YOUR_FIREBASE_PROJECT_ID \
  OPENROUTER_API_KEY=YOUR_OPENROUTER_API_KEY \
  SILICONFLOW_API_KEY=YOUR_SILICONFLOW_API_KEY
```

`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` are injected by Supabase into
deployed functions. Set them only when serving locally.

Local:

```powershell
Copy-Item supabase/functions/.env.example supabase/functions/.env
# fill the file, then
supabase functions serve --env-file supabase/functions/.env
```

`supabase/functions/.env` is ignored by Git.

## 3. Supabase CLI configuration

`supabase/config.toml` is committed. It:

- registers Firebase as a third-party auth provider (replace
  `YOUR_FIREBASE_PROJECT_ID` before `supabase start`),
- sets `verify_jwt = false` for `generation-worker` and `billing-worker`
  because both verify Firebase tokens inside the function.

The real project link is local state:

```bash
supabase login
supabase link --project-ref YOUR_PROJECT_REF
```

Do not commit `.supabase/`, `supabase/.temp/` or the linked ref.

## 4. What is protected by Git

`.gitignore` blocks `.env`, `dart_defines.json`, `google-services.json`,
Firebase admin/service-account JSON, `*.pem`, `*.p12`, keystores, `key.properties`
and `node_modules/`. Only `*.example` templates are committed.

If a credential is ever committed, rotate it in the provider dashboard; deleting
the file is not enough.

## 5. Missing configuration behaviour

| Missing | Result |
| --- | --- |
| Firebase values | `/setup` configuration-required screen |
| Supabase URL/key | `/setup`; no profile/data calls |
| Google Web client ID | Email login works; Google button is disabled with a reason |
| AI keys | Generation function returns `not_configured` (HTTP 503); no crash |
| Function secrets | Billing/generation return `not_configured`; no fake success |
