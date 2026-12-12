# Supabase setup (database, Storage, Functions)

Supabase stores profiles, projects, images, generation jobs, credits and
subscriptions. Supabase Auth is intentionally **not** used.

## 1. Create the project

1. Create a Supabase project and note the **Project URL** and **anon /
   publishable key** (Project settings → API).
2. Put them in `dart_defines.json` as `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
3. The service-role key never goes in the app. It is injected into deployed Edge
   Functions by Supabase.

## 2. Register Firebase as a third-party auth provider

Dashboard → **Authentication → Third-Party Auth → Add provider → Firebase**,
enter the Firebase **Project ID**.

Equivalent CLI config is committed in `supabase/config.toml`:

```toml
[auth.third_party.firebase]
enabled = true
project_id = "YOUR_FIREBASE_PROJECT_ID"
```

Replace the placeholder locally before `supabase start`. Do not enable Supabase
email/password or any other provider.

## 3. Confirm the custom role claim

Supabase needs `role: authenticated` on the Firebase token. Follow
[firebase-setup.md](firebase-setup.md) §6. Without it, queries run as `anon` and
RLS denies access even though the Firebase login succeeded.

## 4. Link the CLI and apply migrations

```bash
supabase login
supabase link --project-ref YOUR_PROJECT_REF
supabase db push
```

Or run the four files in `supabase/migrations/` in order in the SQL editor. See
[database-setup.md](database-setup.md).

## 5. Storage

The migration creates the private `project-media` bucket and policies. Confirm
in **Storage**:

- bucket exists,
- public = false,
- 25 MiB limit,
- MIME types: jpeg/png/webp/heic/heif.

See [storage-setup.md](storage-setup.md).

## 6. Edge Functions

Deploy both functions with gateway JWT verification disabled. Each function
verifies the Firebase ID token itself with Google JWKS.

```bash
supabase functions deploy generation-worker --no-verify-jwt
supabase functions deploy billing-worker --no-verify-jwt
```

See [edge-functions.md](edge-functions.md) for secrets, local serving and logs.

## 7. How the Flutter client talks to Supabase

`lib/app/bootstrap.dart`:

```dart
await Supabase.initialize(
  url: environment.supabaseUrl,
  publishableKey: environment.supabaseKey,
  accessToken: _firebaseIdToken, // FirebaseAuth.currentUser?.getIdToken()
);
```

Every PostgREST, Storage, Realtime and Functions request therefore carries the
Firebase ID token. The server-side policies use `auth.jwt() ->> 'sub'`.

If Supabase is not configured, the app does not fake requests; it opens the
configuration-required screen.

## 8. Security checks in the dashboard

- API settings: only anon/publishable key is used by the app.
- Database → Policies: RLS enabled on all Part 2–5 tables.
- Storage → project-media: private, owner-folder policies.
- Edge Functions: secrets set; no secret appears in logs.
- Auth → Third-Party: Firebase only; Supabase email provider disabled if you do
  not want a second login path.

## 9. Common errors

| Error | Cause |
| --- | --- |
| `permission denied for table …` | token lacks `role: authenticated`, or RLS policy missing |
| `invalid input syntax for type uuid` | a policy used `auth.uid()` instead of `auth.jwt()->>'sub'` |
| `new row violates row-level security policy` | insert body UID does not match token `sub` |
| Storage 403 on upload | path not under `<uid>/projects/<projectId>/…` or bucket private policy missing |
| Functions 401 | expired/invalid Firebase token; sign in again |
| Functions 503 `not_configured` | server secrets missing |
