-- StillCraft RLS verification (safe: everything rolls back).
-- Run in the Supabase SQL editor as the project owner/service role.
-- It creates two temporary profiles, simulates each Firebase token, and proves
-- one user cannot read or update the other's rows. Nothing is committed.

begin;

insert into public.profiles (firebase_uid, full_name, email, provider)
values
  ('rls_test_user_a', 'RLS Test A', 'rls-a@example.invalid', 'password'),
  ('rls_test_user_b', 'RLS Test B', 'rls-b@example.invalid', 'password')
on conflict (firebase_uid) do nothing;

-- Simulate user A's verified Firebase token (role claim included).
set local role authenticated;
set local request.jwt.claims = '{"sub":"rls_test_user_a","role":"authenticated"}';

do $$
declare
  visible_profiles integer;
  visible_accounts integer;
  updated_b integer;
begin
  select count(*) into visible_profiles
  from public.profiles
  where firebase_uid in ('rls_test_user_a', 'rls_test_user_b');

  if visible_profiles <> 1 then
    raise exception 'RLS FAIL: user A sees % profiles (expected 1)', visible_profiles;
  end if;

  select count(*) into visible_accounts
  from public.credit_accounts
  where firebase_uid in ('rls_test_user_a', 'rls_test_user_b');

  if visible_accounts <> 1 then
    raise exception 'RLS FAIL: user A sees % credit accounts (expected 1)', visible_accounts;
  end if;

  update public.profiles
  set full_name = 'HACKED'
  where firebase_uid = 'rls_test_user_b';
  get diagnostics updated_b = row_count;

  if updated_b <> 0 then
    raise exception 'RLS FAIL: user A updated user B''s profile';
  end if;

  raise notice 'RLS PASS: user A sees only their own profile/account and cannot update B.';
end $$;

-- Client roles must not execute billing RPCs.
do $$
begin
  if has_function_privilege(
    'authenticated',
    'public.billing_apply_credit(text,integer,text,text,text,text,text)',
    'EXECUTE'
  ) then
    raise exception 'PRIVILEGE FAIL: authenticated can execute billing_apply_credit';
  end if;
  raise notice 'PRIVILEGE PASS: authenticated cannot execute billing_apply_credit.';
end $$;

rollback;

-- Expected output: two NOTICE lines beginning with RLS PASS and PRIVILEGE PASS.
-- If a check fails, the transaction raises and rolls back automatically.
