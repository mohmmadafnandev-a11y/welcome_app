-- StillCraft Part 2 — profiles table and row-level security.
--
-- Run in the Supabase SQL editor or as a migration. Requires Firebase to be
-- configured as a Third-Party Auth provider in Supabase and every Firebase
-- user to carry the custom claim role = 'authenticated'.
--
-- Firebase UIDs are strings, not UUIDs, so policies use auth.jwt()->>'sub'
-- rather than auth.uid() (which would try to cast the subject to uuid).

create table if not exists public.profiles (
  firebase_uid text primary key,
  full_name text not null default '',
  email text not null default '',
  provider text not null default 'password',
  email_verified boolean not null default false,
  terms_accepted boolean not null default false,
  terms_version text,
  terms_accepted_at timestamptz,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.profiles force row level security;

-- Re-running this script should replace policies rather than fail.
drop policy if exists "profiles_select_own" on public.profiles;
drop policy if exists "profiles_insert_own" on public.profiles;
drop policy if exists "profiles_update_own" on public.profiles;

create policy "profiles_select_own"
  on public.profiles
  for select
  to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "profiles_insert_own"
  on public.profiles
  for insert
  to authenticated
  with check (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "profiles_update_own"
  on public.profiles
  for update
  to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'))
  with check (firebase_uid = (select auth.jwt() ->> 'sub'));

-- No delete policy: account deletion is a later part of the product.
-- Column privileges keep a client from rewriting identifiers it does not own.
revoke all on public.profiles from anon, authenticated;
grant select, insert on public.profiles to authenticated;
grant update (
  full_name,
  email,
  provider,
  email_verified,
  terms_accepted,
  terms_version,
  terms_accepted_at
) on public.profiles to authenticated;

-- Keep the table owner/service role able to maintain data if needed.
grant all on public.profiles to service_role;
