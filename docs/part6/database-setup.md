# Database setup

The canonical migrations are in `supabase/migrations/`. They are ordered,
idempotent and safe to re-run. They do not drop user data.

## Order

| # | Migration | Contents |
| --- | --- | --- |
| 1 | `20261201000000_profiles.sql` | `profiles`, RLS, column grants |
| 2 | `20261202000000_projects_storage.sql` | `projects`, `project_images`, private bucket + Storage policies |
| 3 | `20261203000000_generation.sql` | `generation_jobs`, `generation_outputs`, `image_edits`, Realtime publication |
| 4 | `20261204000000_billing.sql` | plans, credit accounts/ledger, subscriptions, billing RPCs, provisioning |

Apply all four. Part 5 alters tables created by Parts 3–4, so order matters.

## Option A — Supabase CLI (recommended)

```bash
supabase login
supabase link --project-ref YOUR_PROJECT_REF
supabase db push
```

`supabase db push` records applied versions in
`supabase_migrations.schema_migrations`. If you already applied the old docs SQL
manually, the files are idempotent and will not duplicate tables or welcome
credits.

## Option B — SQL editor

Open each file in order and run it completely. Do not run Part 5 before Part 4.

## Verification SQL

Run in the SQL editor (service role). These are read-only.

```sql
-- 1. All expected tables exist
select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in (
    'profiles','projects','project_images',
    'generation_jobs','generation_outputs','image_edits',
    'billing_settings','plans','credit_packs','credit_accounts',
    'credit_transactions','subscriptions','credit_purchases'
  )
order by table_name;

-- 2. RLS is enabled and forced where expected
select relname, relrowsecurity, relforcerowsecurity
from pg_class
where relnamespace = 'public'::regnamespace
  and relname in ('profiles','projects','project_images',
                  'generation_jobs','generation_outputs','image_edits',
                  'credit_accounts','credit_transactions','subscriptions',
                  'credit_purchases','plans','credit_packs','billing_settings')
order by relname;

-- 3. Every profile has a credit account (must return 0)
select count(*) as missing_accounts
from public.profiles p
left join public.credit_accounts a on a.firebase_uid = p.firebase_uid
where a.firebase_uid is null;

-- 4. Welcome credits granted once (must return 0)
select firebase_uid, count(*) as welcome_rows
from public.credit_transactions
where idempotency_key = 'welcome:' || firebase_uid
group by firebase_uid
having count(*) > 1;

-- 5. Bucket is private with the expected limit
select id, public, file_size_limit, allowed_mime_types
from storage.buckets where id = 'project-media';

-- 6. Billing RPCs are not executable by clients
select routine_name, grantee, privilege_type
from information_schema.routine_privileges
where routine_schema = 'public'
  and routine_name like 'billing_%'
order by routine_name, grantee;
```

Expected: no table missing, RLS true, forced true for user tables, zero missing
accounts, zero duplicate welcome rows, bucket private, billing RPC grants only
for `service_role`/owner.

## Ownership and deletion behaviour

- `profiles.firebase_uid` is the text primary key.
- `projects` and `project_images` cascade on profile deletion.
- The composite FK `(project_id, firebase_uid)` prevents attaching an image to
  another user's project.
- `credit_accounts`, `credit_transactions`, `subscriptions` and
  `credit_purchases` cascade from `profiles`.
- `crud` triggers keep identity columns immutable during idempotent upserts.
- No migration truncates or resets existing data.

## Troubleshooting

| Error | Fix |
| --- | --- |
| `relation "profiles" does not exist` | Run migration 1 first |
| `function billing_ensure_account does not exist` | Run migration 4 |
| `duplicate key value violates unique constraint` in a migration | A file was edited non-idempotently; restore the committed file and re-run |
| `must be owner of table objects` on Storage policies | Run with the project owner/service role in the SQL editor, not anon |
| migration history conflict | If the SQL was applied manually, mark the migration as applied (`supabase migration repair --status applied <version>`) rather than re-creating objects |
