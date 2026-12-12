# Setup and deployment

## 1. Apply the migration

Open the Supabase SQL editor for the project that already hosts Parts 2–4 and
run [`supabase_billing.sql`](./supabase_billing.sql) in one transaction.

It:

- adds `billing_attempt` to `generation_jobs` and `attempt_count` to
  `generation_outputs` (idempotent),
- creates and seeds `billing_settings`, `plans`, `credit_packs`,
- creates `credit_accounts`, `credit_transactions`, `subscriptions`,
  `credit_purchases`,
- creates indexes and the four billing RPCs,
- creates the `profiles_provision_billing` trigger and backfills existing
  profiles,
- enables and forces RLS, revokes client writes and grants `SELECT` only.

Every statement is idempotent (`if not exists`, `create or replace`,
`on conflict do nothing`). Re-running is safe; welcome credits are keyed by
`welcome:<uid>` and are not duplicated.

Verify:

```sql
select id, display_name, credit_allowance, welcome_credits
from public.plans order by sort_order;

select firebase_uid, plan_id, balance, welcome_granted_at
from public.credit_accounts limit 5;

select count(*) from public.profiles p
left join public.credit_accounts a on a.firebase_uid = p.firebase_uid
where a.firebase_uid is null;   -- must be 0 after the backfill
```

## 2. Deploy the Edge Functions

Both functions must skip Supabase JWT verification because they verify Firebase
tokens themselves.

```bash
supabase functions deploy billing-worker --no-verify-jwt
supabase functions deploy generation-worker --no-verify-jwt
```

Existing secrets (set once per project):

```bash
supabase secrets set \
  SUPABASE_URL=... \
  SUPABASE_SERVICE_ROLE_KEY=... \
  FIREBASE_PROJECT_ID=... \
  OPENROUTER_API_KEY=... \
  SILICONFLOW_API_KEY=...
```

`billing-worker` only needs the first three. `assertBillingConfigured()` reports
`not_configured` (HTTP 503) instead of crashing when they are absent.

Smoke test with a real Firebase ID token:

```bash
curl -sS -X POST "$SUPABASE_URL/functions/v1/billing-worker" \
  -H "Authorization: Bearer $FIREBASE_ID_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"action":"summary"}'
```

Expected: the Free plan, the welcome grant in the ledger and a non-negative
balance. A missing token returns 401; an unverified email returns 403.

## 3. Configure plans and costs

Development defaults are applied by the migration:

- free welcome credits: 20,
- generation/edit cost: 5 credits,
- Starter/Pro allowances: `NULL` (to be announced),
- demo upgrades: enabled.

Change values in SQL, not in the app:

```sql
update public.billing_settings
set generation_credit_cost = 5,
    edit_credit_cost = 5,
    demo_upgrades_enabled = true;

update public.plans
set credit_allowance = 120, price_cents = 900, currency = 'usd'
where id = 'starter';
```

Leave `price_cents` and `currency` null until pricing is final. The UI renders
“Pricing to be announced” in that case.

## 4. Build the app

No new required `--dart-define` values. The existing Firebase and Supabase
configuration is enough. `billing-worker` is called through the existing
Supabase client.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_ANON_KEY=...
```

## 5. Before launch

```sql
update public.billing_settings set demo_upgrades_enabled = false;
```

This disables every demo activation. Plan changes stay unavailable until a real
payment provider is implemented and verified server-side.

## Rollback

The schema is additive. To remove Part 5:

1. Disable demo upgrades and deploy the Part 4 functions (without billing hooks).
2. Drop the trigger and functions, then the new tables:

```sql
drop trigger if exists profiles_provision_billing on public.profiles;
drop function if exists public.stillcraft_provision_billing();
drop function if exists public.billing_period_usage(text);
drop function if exists public.billing_upgrade_demo(text, text);
drop function if exists public.billing_apply_credit(text, integer, text, text, text, text, text);
drop function if exists public.billing_ensure_account(text);
drop table if exists public.credit_purchases, public.subscriptions,
  public.credit_transactions, public.credit_accounts, public.credit_packs,
  public.plans, public.billing_settings;
alter table public.generation_jobs drop column if exists billing_attempt;
alter table public.generation_outputs drop column if exists attempt_count;
```

Dropping the tables removes all balances and history. Export the ledger first if
it has production value.
