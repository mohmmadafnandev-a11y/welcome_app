-- StillCraft Part 4 — durable generation jobs, outputs and editing history.
--
-- Prerequisites:
--   1. Part 2 has been applied (`public.profiles`, Firebase third-party auth).
--   2. Part 3 has been applied (`public.projects`, `public.project_images`,
--      the private `project-media` bucket and their RLS policies).
--   3. Every Firebase user carries the custom claim role = 'authenticated'.
--
-- All generation writes are performed by the `generation-worker` Edge Function
-- with the service role. Authenticated clients can only read their own rows.
-- That is deliberate: job state, output state, provider choice and image
-- promotion must not be client-controlled.

-- ---------------------------------------------------------------------------
-- Generated/edited image lineage
-- ---------------------------------------------------------------------------

alter table public.project_images
  add column if not exists parent_image_id text;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'project_images_parent_image_fkey'
  ) then
    alter table public.project_images
      add constraint project_images_parent_image_fkey
      foreign key (parent_image_id) references public.project_images (id)
      on delete set null;
  end if;
end;
$$;

create index if not exists project_images_parent_idx
  on public.project_images (parent_image_id);

-- Keep the identity guard (Part 3) and extend it to lineage: a generated image
-- cannot be re-parented to another thumbnail.
create or replace function public.stillcraft_guard_image_identity()
returns trigger
language plpgsql
as $$
begin
  if new.id <> old.id
     or new.project_id <> old.project_id
     or new.firebase_uid <> old.firebase_uid
     or coalesce(new.parent_image_id, '') <> coalesce(old.parent_image_id, '') then
    raise exception 'image identity is immutable' using errcode = '42501';
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Generation jobs
-- ---------------------------------------------------------------------------

create table if not exists public.generation_jobs (
  id text primary key,
  firebase_uid text not null references public.profiles (firebase_uid)
    on delete cascade,
  project_id text not null,
  job_type text not null check (job_type in ('generate', 'edit')),
  status text not null default 'queued' check (
    status in (
      'queued', 'preparing', 'generating', 'saving',
      'completed', 'partially_completed', 'failed', 'cancelled'
    )
  ),
  provider text not null default 'siliconflow',
  text_model text,
  image_model text,
  request jsonb not null default '{}'::jsonb,
  requested_count smallint not null default 1
    check (requested_count between 1 and 5),
  completed_count smallint not null default 0,
  failed_count smallint not null default 0,
  client_request_id text not null,
  error_code text,
  error_message text,
  cancel_requested boolean not null default false,
  started_at timestamptz,
  finished_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint generation_jobs_project_owner_fkey
    foreign key (project_id, firebase_uid)
    references public.projects (id, firebase_uid)
    on delete cascade,
  constraint generation_jobs_id_owner_key unique (id, firebase_uid),
  constraint generation_jobs_client_request_key
    unique (firebase_uid, client_request_id)
);

create index if not exists generation_jobs_owner_created_idx
  on public.generation_jobs (firebase_uid, created_at desc);
create index if not exists generation_jobs_project_created_idx
  on public.generation_jobs (project_id, created_at desc);
create index if not exists generation_jobs_active_idx
  on public.generation_jobs (firebase_uid, status)
  where status in ('queued', 'preparing', 'generating', 'saving');

-- ---------------------------------------------------------------------------
-- One row per requested variation (or the single edit output)
-- ---------------------------------------------------------------------------

create table if not exists public.generation_outputs (
  id text primary key,
  job_id text not null,
  firebase_uid text not null,
  project_id text not null,
  variation_index smallint not null check (variation_index between 1 and 5),
  status text not null default 'queued' check (
    status in ('queued', 'generating', 'saving', 'completed', 'failed', 'cancelled')
  ),
  image_id text references public.project_images (id) on delete set null,
  parent_image_id text references public.project_images (id) on delete set null,
  edit_instruction text not null default '',
  mask_path text,
  replacement_path text,
  provider text not null default 'siliconflow',
  model text,
  error_code text,
  error_message text,
  started_at timestamptz,
  finished_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint generation_outputs_job_owner_fkey
    foreign key (job_id, firebase_uid)
    references public.generation_jobs (id, firebase_uid)
    on delete cascade,
  constraint generation_outputs_project_owner_fkey
    foreign key (project_id, firebase_uid)
    references public.projects (id, firebase_uid)
    on delete cascade,
  constraint generation_outputs_job_variation_key
    unique (job_id, variation_index)
);

create index if not exists generation_outputs_job_idx
  on public.generation_outputs (job_id, variation_index);
create index if not exists generation_outputs_owner_idx
  on public.generation_outputs (firebase_uid, created_at desc);

-- ---------------------------------------------------------------------------
-- Persistent editing history (parent → result, instruction, mask, provider)
-- ---------------------------------------------------------------------------

create table if not exists public.image_edits (
  id text primary key,
  firebase_uid text not null references public.profiles (firebase_uid)
    on delete cascade,
  project_id text not null,
  parent_image_id text not null,
  result_image_id text references public.project_images (id) on delete set null,
  job_id text,
  instruction text not null default '',
  mode text not null default 'whole_image'
    check (mode in ('whole_image', 'region')),
  mask_path text,
  replacement_path text,
  provider text not null default 'siliconflow',
  model text,
  status text not null default 'processing' check (
    status in ('processing', 'completed', 'failed')
  ),
  error_code text,
  error_message text,
  kept_at timestamptz,
  created_at timestamptz not null default now(),
  completed_at timestamptz,
  constraint image_edits_project_owner_fkey
    foreign key (project_id, firebase_uid)
    references public.projects (id, firebase_uid)
    on delete cascade,
  constraint image_edits_parent_fkey
    foreign key (parent_image_id) references public.project_images (id)
    on delete cascade,
  constraint image_edits_job_fkey
    foreign key (job_id) references public.generation_jobs (id)
    on delete set null
);

create index if not exists image_edits_parent_idx
  on public.image_edits (parent_image_id, created_at desc);
create index if not exists image_edits_owner_idx
  on public.image_edits (firebase_uid, created_at desc);

-- ---------------------------------------------------------------------------
-- updated_at maintenance (client never writes these tables)
-- ---------------------------------------------------------------------------

create or replace function public.stillcraft_touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists generation_jobs_touch on public.generation_jobs;
create trigger generation_jobs_touch
  before update on public.generation_jobs
  for each row execute function public.stillcraft_touch_updated_at();

drop trigger if exists generation_outputs_touch on public.generation_outputs;
create trigger generation_outputs_touch
  before update on public.generation_outputs
  for each row execute function public.stillcraft_touch_updated_at();

-- ---------------------------------------------------------------------------
-- Row-level security — authenticated clients are read-only
-- ---------------------------------------------------------------------------

alter table public.generation_jobs enable row level security;
alter table public.generation_jobs force row level security;
alter table public.generation_outputs enable row level security;
alter table public.generation_outputs force row level security;
alter table public.image_edits enable row level security;
alter table public.image_edits force row level security;

drop policy if exists "generation_jobs_select_own" on public.generation_jobs;
drop policy if exists "generation_outputs_select_own" on public.generation_outputs;
drop policy if exists "image_edits_select_own" on public.image_edits;

create policy "generation_jobs_select_own"
  on public.generation_jobs for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "generation_outputs_select_own"
  on public.generation_outputs for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "image_edits_select_own"
  on public.image_edits for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

revoke all on public.generation_jobs from anon, authenticated;
revoke all on public.generation_outputs from anon, authenticated;
revoke all on public.image_edits from anon, authenticated;

grant select on public.generation_jobs to authenticated;
grant select on public.generation_outputs to authenticated;
grant select on public.image_edits to authenticated;

grant all on public.generation_jobs to service_role;
grant all on public.generation_outputs to service_role;
grant all on public.image_edits to service_role;

-- ---------------------------------------------------------------------------
-- Realtime publication (client also polls as a fallback)
-- ---------------------------------------------------------------------------

do $$
begin
  begin
    alter publication supabase_realtime add table public.generation_jobs;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.generation_outputs;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.image_edits;
  exception when duplicate_object then null;
  end;
end;
$$;
