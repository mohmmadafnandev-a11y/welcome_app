-- StillCraft Part 5 — subscription plans, credit accounts, credit ledger,
-- atomic credit operations and demo plan activation.
--
-- Prerequisites: Part 2 (`public.profiles`) and Parts 3–4 are applied.
-- Firebase UIDs are text; policies use auth.jwt()->>'sub'.
--
-- All credit and subscription writes happen through the `billing-worker` Edge
-- Function with the service role. Clients receive SELECT-only grants.
--
-- Development defaults (not final commercial decisions):
--   * Free plan welcome credits: 20
--   * Generation/edit credit cost: 5
--   * Starter/Pro monthly allowances: NULL = undecided
--   * Demo upgrades: enabled. Set demo_upgrades_enabled = false before launch.

-- ---------------------------------------------------------------------------
-- Billing columns added to Part 4 generation tables
-- ---------------------------------------------------------------------------

alter table public.generation_jobs
  add column if not exists billing_attempt integer not null default 0;
alter table public.generation_outputs
  add column if not exists attempt_count integer not null default 0;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table if not exists public.billing_settings (
  id boolean primary key default true check (id),
  generation_credit_cost integer not null default 5
    check (generation_credit_cost between 0 and 100),
  edit_credit_cost integer not null default 5
    check (edit_credit_cost between 0 and 100),
  demo_upgrades_enabled boolean not null default true,
  credit_expiry_days integer check (credit_expiry_days is null or credit_expiry_days > 0),
  updated_at timestamptz not null default now()
);

insert into public.billing_settings (
  id, generation_credit_cost, edit_credit_cost, demo_upgrades_enabled,
  credit_expiry_days
) values (true, 5, 5, true, null)
on conflict (id) do nothing;

create table if not exists public.plans (
  id text primary key check (id ~ '^[a-z0-9_-]{1,32}$'),
  display_name text not null,
  description text not null default '',
  -- NULL means the monthly quantity has not been decided yet. The UI must not
  -- invent a number; it shows the allowance as "to be announced".
  credit_allowance integer check (credit_allowance is null or credit_allowance >= 0),
  welcome_credits integer not null default 0 check (welcome_credits >= 0),
  billing_interval text not null default 'monthly'
    check (billing_interval in ('none', 'monthly', 'yearly')),
  features text[] not null default '{}',
  entitlements jsonb not null default '{}'::jsonb,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  -- Reserved for a future payment provider. No prices are rendered until set.
  price_cents integer check (price_cents is null or price_cents >= 0),
  currency text,
  provider_product_ids jsonb not null default '{}'::jsonb,
  credit_expiry_days integer check (credit_expiry_days is null or credit_expiry_days > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

insert into public.plans (
  id, display_name, description, credit_allowance, welcome_credits,
  billing_interval, features, entitlements, is_active, sort_order
) values
  (
    'free',
    'Free',
    'Start creating with a welcome credit allocation.',
    null,
    20,
    'none',
    array[
      'Welcome credits included',
      '5 credits per generated thumbnail',
      'Basic generation access'
    ],
    '{"generation": true, "editing": true, "priority_queue": false}'::jsonb,
    true,
    0
  ),
  (
    'starter',
    'Starter',
    'A higher usage allowance for regular creators.',
    null,
    0,
    'monthly',
    array[
      'Higher monthly credit allowance (to be announced)',
      'More generation capacity',
      'All Free plan features'
    ],
    '{"generation": true, "editing": true, "priority_queue": true}'::jsonb,
    true,
    10
  ),
  (
    'pro',
    'Pro',
    'Advanced entitlements for high-volume creators.',
    null,
    0,
    'monthly',
    array[
      'Highest monthly credit allowance (to be announced)',
      'Advanced plan entitlements',
      'All Starter plan features'
    ],
    '{"generation": true, "editing": true, "priority_queue": true, "advanced": true}'::jsonb,
    true,
    20
  )
on conflict (id) do nothing;

create table if not exists public.credit_packs (
  id text primary key check (id ~ '^[a-z0-9_-]{1,32}$'),
  display_name text not null,
  description text not null default '',
  credits integer not null check (credits > 0),
  price_cents integer check (price_cents is null or price_cents >= 0),
  currency text,
  provider_product_ids jsonb not null default '{}'::jsonb,
  is_available boolean not null default false,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Catalogue preview only. Every pack is unavailable and unpriced until a
-- payment provider and final prices are configured.
insert into public.credit_packs (
  id, display_name, description, credits, price_cents, currency,
  is_available, sort_order
) values
  ('credits_small', 'Small pack', 'A few extra generations.', 20, null, null, false, 0),
  ('credits_medium', 'Medium pack', 'More room for a busy week.', 60, null, null, false, 10),
  ('credits_large', 'Large pack', 'For heavy production schedules.', 150, null, null, false, 20)
on conflict (id) do nothing;

create table if not exists public.credit_accounts (
  firebase_uid text primary key
    references public.profiles (firebase_uid) on delete cascade,
  plan_id text not null references public.plans (id),
  balance integer not null default 0 check (balance >= 0),
  plan_started_at timestamptz not null default now(),
  plan_renews_at timestamptz,
  welcome_granted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.credit_transactions (
  id uuid primary key default gen_random_uuid(),
  firebase_uid text not null
    references public.profiles (firebase_uid) on delete cascade,
  kind text not null check (kind in (
    'welcome',
    'plan_allocation',
    'generation_charge',
    'generation_refund',
    'purchase',
    'adjustment',
    'expiry',
    'reversal'
  )),
  amount integer not null check (amount <> 0),
  balance_after integer not null check (balance_after >= 0),
  description text not null default '',
  reference_type text,
  reference_id text,
  idempotency_key text not null,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  constraint credit_transactions_idempotency_key
    unique (firebase_uid, idempotency_key)
);

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  firebase_uid text not null unique
    references public.profiles (firebase_uid) on delete cascade,
  plan_id text not null references public.plans (id),
  status text not null default 'active' check (status in (
    'active', 'cancelled', 'expired'
  )),
  is_demo boolean not null default false,
  started_at timestamptz not null default now(),
  current_period_start timestamptz not null default now(),
  current_period_end timestamptz,
  cancelled_at timestamptz,
  provider text,
  provider_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.credit_purchases (
  id uuid primary key default gen_random_uuid(),
  firebase_uid text not null
    references public.profiles (firebase_uid) on delete cascade,
  pack_id text not null references public.credit_packs (id),
  credits integer not null check (credits > 0),
  amount_cents integer check (amount_cents is null or amount_cents >= 0),
  currency text,
  provider text,
  provider_reference text,
  status text not null default 'pending' check (status in (
    'pending', 'verified', 'failed', 'refunded'
  )),
  idempotency_key text not null,
  created_at timestamptz not null default now(),
  verified_at timestamptz,
  constraint credit_purchases_idempotency_key
    unique (firebase_uid, idempotency_key)
);

-- ---------------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------------

create index if not exists credit_transactions_owner_created_idx
  on public.credit_transactions (firebase_uid, created_at desc);
create index if not exists credit_transactions_reference_idx
  on public.credit_transactions (reference_type, reference_id);
create index if not exists plans_active_sort_idx
  on public.plans (is_active, sort_order);
create index if not exists credit_packs_sort_idx
  on public.credit_packs (is_available, sort_order);

-- ---------------------------------------------------------------------------
-- Atomic credit operations (service role only)
-- ---------------------------------------------------------------------------

create or replace function public.billing_ensure_account(p_uid text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_plan public.plans%rowtype;
  v_account public.credit_accounts%rowtype;
  v_rows integer := 0;
  v_balance integer := 0;
begin
  if p_uid is null or p_uid = '' or length(p_uid) > 100 then
    raise exception 'invalid_uid' using errcode = '22023';
  end if;

  select * into v_plan
  from public.plans
  where id = 'free' and is_active;
  if not found then
    raise exception 'free_plan_missing' using errcode = 'P0001';
  end if;

  insert into public.credit_accounts (firebase_uid, plan_id, balance, plan_started_at)
  values (p_uid, v_plan.id, 0, now())
  on conflict (firebase_uid) do nothing;
  get diagnostics v_rows = row_count;

  select * into v_account
  from public.credit_accounts
  where firebase_uid = p_uid
  for update;

  if not found then
    raise exception 'account_missing' using errcode = 'P0001';
  end if;

  if not exists (
    select 1 from public.credit_transactions
    where firebase_uid = p_uid and idempotency_key = 'welcome:' || p_uid
  ) and coalesce(v_plan.welcome_credits, 0) > 0 then
    v_balance := v_account.balance + v_plan.welcome_credits;
    update public.credit_accounts
    set balance = v_balance,
        welcome_granted_at = coalesce(welcome_granted_at, now()),
        updated_at = now()
    where firebase_uid = p_uid;

    insert into public.credit_transactions (
      firebase_uid, kind, amount, balance_after, description,
      reference_type, reference_id, idempotency_key
    ) values (
      p_uid, 'welcome', v_plan.welcome_credits, v_balance,
      'Welcome credits for the Free plan',
      'plan', v_plan.id, 'welcome:' || p_uid
    );
  end if;
end;
$$;

create or replace function public.billing_apply_credit(
  p_uid text,
  p_amount integer,
  p_kind text,
  p_idempotency_key text,
  p_description text,
  p_reference_type text default null,
  p_reference_id text default null
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_balance integer;
  v_new_balance integer;
  v_expiry_days integer;
  v_expires_at timestamptz;
  v_plan_id text;
begin
  if p_amount is null or p_amount = 0 then
    raise exception 'invalid_credit_amount' using errcode = '22023';
  end if;
  if p_kind not in (
    'welcome', 'plan_allocation', 'generation_charge', 'generation_refund',
    'purchase', 'adjustment', 'expiry', 'reversal'
  ) then
    raise exception 'invalid_credit_kind' using errcode = '22023';
  end if;
  if p_idempotency_key is null
     or length(p_idempotency_key) < 1
     or length(p_idempotency_key) > 180 then
    raise exception 'invalid_idempotency_key' using errcode = '22023';
  end if;

  perform public.billing_ensure_account(p_uid);

  select balance, plan_id into v_balance, v_plan_id
  from public.credit_accounts
  where firebase_uid = p_uid
  for update;

  if exists (
    select 1 from public.credit_transactions
    where firebase_uid = p_uid and idempotency_key = p_idempotency_key
  ) then
    return v_balance;
  end if;

  v_new_balance := v_balance + p_amount;
  if v_new_balance < 0 then
    raise exception 'insufficient_credits' using errcode = 'P0001';
  end if;

  if p_kind in ('welcome', 'plan_allocation', 'purchase') then
    select credit_expiry_days into v_expiry_days
    from public.plans where id = v_plan_id;
    if v_expiry_days is not null then
      v_expires_at := now() + make_interval(days => v_expiry_days);
    end if;
  end if;

  update public.credit_accounts
  set balance = v_new_balance, updated_at = now()
  where firebase_uid = p_uid;

  insert into public.credit_transactions (
    firebase_uid, kind, amount, balance_after, description,
    reference_type, reference_id, idempotency_key, expires_at
  ) values (
    p_uid, p_kind, p_amount, v_new_balance, coalesce(p_description, ''),
    p_reference_type, p_reference_id, p_idempotency_key, v_expires_at
  );

  return v_new_balance;
end;
$$;

create or replace function public.billing_upgrade_demo(
  p_uid text,
  p_plan_id text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_plan public.plans%rowtype;
  v_account public.credit_accounts%rowtype;
  v_demo boolean := false;
  v_period_end timestamptz;
begin
  perform public.billing_ensure_account(p_uid);

  if p_plan_id is null or p_plan_id !~ '^[a-z0-9_-]{1,32}$' then
    raise exception 'unknown_plan' using errcode = '22023';
  end if;

  select demo_upgrades_enabled into v_demo
  from public.billing_settings where id = true;
  if not coalesce(v_demo, false) then
    raise exception 'demo_upgrades_disabled' using errcode = 'P0001';
  end if;

  select * into v_plan
  from public.plans
  where id = p_plan_id and is_active;
  if not found then
    raise exception 'unknown_plan' using errcode = 'P0001';
  end if;

  select * into v_account
  from public.credit_accounts
  where firebase_uid = p_uid
  for update;

  if v_account.plan_id = v_plan.id then
    return;
  end if;

  v_period_end := case v_plan.billing_interval
    when 'monthly' then now() + interval '1 month'
    when 'yearly' then now() + interval '1 year'
    else null
  end;

  update public.credit_accounts
  set plan_id = v_plan.id,
      plan_started_at = now(),
      plan_renews_at = v_period_end,
      updated_at = now()
  where firebase_uid = p_uid;

  insert into public.subscriptions (
    firebase_uid, plan_id, status, is_demo, started_at,
    current_period_start, current_period_end
  ) values (
    p_uid, v_plan.id, 'active', true, now(), now(), v_period_end
  )
  on conflict (firebase_uid) do update
    set plan_id = excluded.plan_id,
        status = 'active',
        is_demo = true,
        started_at = excluded.started_at,
        current_period_start = excluded.current_period_start,
        current_period_end = excluded.current_period_end,
        cancelled_at = null,
        updated_at = now();

  -- Demo mode may grant a configured monthly allowance, but only once per
  -- plan per calendar month. NULL allowances grant nothing.
  if coalesce(v_plan.credit_allowance, 0) > 0 then
    perform public.billing_apply_credit(
      p_uid,
      v_plan.credit_allowance,
      'plan_allocation',
      'demo-allocation:' || p_uid || ':' || v_plan.id || ':'
        || to_char(now(), 'YYYY-MM'),
      'Demo activation of ' || v_plan.display_name || ' — no payment processed',
      'subscription',
      p_uid
    );
  end if;
end;
$$;

create or replace function public.billing_period_usage(p_uid text)
returns table (
  charged_credits integer,
  refunded_credits integer,
  generations integer
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_start timestamptz;
begin
  perform public.billing_ensure_account(p_uid);
  select plan_started_at into v_start
  from public.credit_accounts where firebase_uid = p_uid;

  return query
  select
    coalesce(sum(case when t.kind = 'generation_charge' then -t.amount else 0 end), 0)::integer,
    coalesce(sum(case when t.kind = 'generation_refund' then t.amount else 0 end), 0)::integer,
    count(*) filter (where t.kind = 'generation_charge')::integer
  from public.credit_transactions t
  where t.firebase_uid = p_uid
    and t.created_at >= coalesce(v_start, '-infinity'::timestamptz);
end;
$$;

-- Revoke direct client execution. Only the Edge Function service role may call
-- these RPCs. The trigger below calls the definer-owned function internally.
revoke all on function public.billing_ensure_account(text) from public, anon, authenticated;
revoke all on function public.billing_apply_credit(text, integer, text, text, text, text, text) from public, anon, authenticated;
revoke all on function public.billing_upgrade_demo(text, text) from public, anon, authenticated;
revoke all on function public.billing_period_usage(text) from public, anon, authenticated;

grant execute on function public.billing_ensure_account(text) to service_role;
grant execute on function public.billing_apply_credit(text, integer, text, text, text, text, text) to service_role;
grant execute on function public.billing_upgrade_demo(text, text) to service_role;
grant execute on function public.billing_period_usage(text) to service_role;

-- ---------------------------------------------------------------------------
-- New-user provisioning: every profile gets the Free plan and welcome credits.
-- ---------------------------------------------------------------------------

create or replace function public.stillcraft_provision_billing()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.billing_ensure_account(new.firebase_uid);
  return new;
end;
$$;

drop trigger if exists profiles_provision_billing on public.profiles;
create trigger profiles_provision_billing
  after insert on public.profiles
  for each row execute function public.stillcraft_provision_billing();

-- Backfill existing profiles. Idempotent: welcome credits are granted once.
do $$
declare
  r record;
begin
  for r in select firebase_uid from public.profiles loop
    perform public.billing_ensure_account(r.firebase_uid);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- updated_at triggers
-- ---------------------------------------------------------------------------

create or replace function public.stillcraft_billing_touch()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists billing_settings_touch on public.billing_settings;
create trigger billing_settings_touch
  before update on public.billing_settings
  for each row execute function public.stillcraft_billing_touch();

drop trigger if exists plans_touch on public.plans;
create trigger plans_touch
  before update on public.plans
  for each row execute function public.stillcraft_billing_touch();

drop trigger if exists credit_packs_touch on public.credit_packs;
create trigger credit_packs_touch
  before update on public.credit_packs
  for each row execute function public.stillcraft_billing_touch();

drop trigger if exists credit_accounts_touch on public.credit_accounts;
create trigger credit_accounts_touch
  before update on public.credit_accounts
  for each row execute function public.stillcraft_billing_touch();

drop trigger if exists subscriptions_touch on public.subscriptions;
create trigger subscriptions_touch
  before update on public.subscriptions
  for each row execute function public.stillcraft_billing_touch();

-- ---------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------

alter table public.billing_settings enable row level security;
alter table public.billing_settings force row level security;
alter table public.plans enable row level security;
alter table public.plans force row level security;
alter table public.credit_packs enable row level security;
alter table public.credit_packs force row level security;
alter table public.credit_accounts enable row level security;
alter table public.credit_accounts force row level security;
alter table public.credit_transactions enable row level security;
alter table public.credit_transactions force row level security;
alter table public.subscriptions enable row level security;
alter table public.subscriptions force row level security;
alter table public.credit_purchases enable row level security;
alter table public.credit_purchases force row level security;

drop policy if exists "plans_read_active" on public.plans;
create policy "plans_read_active"
  on public.plans for select to authenticated
  using (is_active);

drop policy if exists "credit_packs_read" on public.credit_packs;
create policy "credit_packs_read"
  on public.credit_packs for select to authenticated
  using (true);

drop policy if exists "credit_accounts_select_own" on public.credit_accounts;
create policy "credit_accounts_select_own"
  on public.credit_accounts for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

drop policy if exists "credit_transactions_select_own" on public.credit_transactions;
create policy "credit_transactions_select_own"
  on public.credit_transactions for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

drop policy if exists "subscriptions_select_own" on public.subscriptions;
create policy "subscriptions_select_own"
  on public.subscriptions for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

drop policy if exists "credit_purchases_select_own" on public.credit_purchases;
create policy "credit_purchases_select_own"
  on public.credit_purchases for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

-- No INSERT/UPDATE/DELETE policies: clients can never alter balances, plans or
-- subscriptions. billing_settings is not exposed to clients at all.

revoke all on public.billing_settings from anon, authenticated;
revoke all on public.plans from anon, authenticated;
revoke all on public.credit_packs from anon, authenticated;
revoke all on public.credit_accounts from anon, authenticated;
revoke all on public.credit_transactions from anon, authenticated;
revoke all on public.subscriptions from anon, authenticated;
revoke all on public.credit_purchases from anon, authenticated;

grant select on public.plans to authenticated;
grant select on public.credit_packs to authenticated;
grant select on public.credit_accounts to authenticated;
grant select on public.credit_transactions to authenticated;
grant select on public.subscriptions to authenticated;
grant select on public.credit_purchases to authenticated;

grant all on public.billing_settings to service_role;
grant all on public.plans to service_role;
grant all on public.credit_packs to service_role;
grant all on public.credit_accounts to service_role;
grant all on public.credit_transactions to service_role;
grant all on public.subscriptions to service_role;
grant all on public.credit_purchases to service_role;
