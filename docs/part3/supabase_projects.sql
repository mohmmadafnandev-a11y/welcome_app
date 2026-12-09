-- StillCraft Part 3 — projects, project images, row-level security and the
-- private `project-media` storage bucket.
--
-- Prerequisites:
--   1. Part 2 has been applied (`public.profiles`, Firebase third-party auth).
--   2. Every Firebase user carries the custom claim role = 'authenticated'.
--   3. Run this in the Supabase SQL editor or as a migration.
--
-- Firebase UIDs are text, not UUIDs. Policies use auth.jwt()->>'sub' rather
-- than auth.uid().

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table if not exists public.projects (
  id text primary key,
  firebase_uid text not null references public.profiles (firebase_uid)
    on delete cascade,
  video_title text not null default '',
  video_description text not null default '',
  keywords text[] not null default '{}',
  thumbnail_description text not null default '',
  style text not null default 'cinematic',
  aspect_ratio text not null default '16:9',
  image_quantity smallint not null default 1
    check (image_quantity between 1 and 5),
  status text not null default 'draft'
    check (status in ('draft', 'generated')),
  cover_image_path text,
  archived_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint projects_id_owner_key unique (id, firebase_uid)
);

create table if not exists public.project_images (
  id text primary key,
  project_id text not null,
  firebase_uid text not null references public.profiles (firebase_uid)
    on delete cascade,
  kind text not null check (kind in ('generated', 'uploaded')),
  category text check (
    category is null
    or category in ('character', 'background', 'object', 'other')
  ),
  storage_path text not null unique,
  mime_type text not null default 'image/jpeg',
  size_bytes bigint,
  width integer,
  height integer,
  original_name text not null default '',
  created_at timestamptz not null default now(),
  -- One project can only own images that carry its owner id.
  constraint project_images_project_owner_fkey
    foreign key (project_id, firebase_uid)
    references public.projects (id, firebase_uid)
    on delete cascade
);

-- ---------------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------------

create index if not exists projects_owner_archive_idx
  on public.projects (firebase_uid, archived_at, created_at desc);
create index if not exists project_images_owner_kind_idx
  on public.project_images (firebase_uid, kind, created_at desc);
create index if not exists project_images_project_idx
  on public.project_images (project_id, created_at);

-- ---------------------------------------------------------------------------
-- Identity is immutable after insert.
--
-- The client uses upsert(onConflict: 'id') so a timed-out retry cannot create
-- duplicates. That requires UPDATE privileges on every upserted column, which
-- would otherwise let a caller rewrite identifiers. These triggers keep `id`,
-- `project_id` and `firebase_uid` fixed even though the column grants allow the
-- conflict-update path. RLS independently checks the JWT subject.
-- ---------------------------------------------------------------------------

create or replace function public.stillcraft_guard_project_identity()
returns trigger
language plpgsql
as $$
begin
  if new.id <> old.id or new.firebase_uid <> old.firebase_uid then
    raise exception 'project identity is immutable' using errcode = '42501';
  end if;
  return new;
end;
$$;

create or replace function public.stillcraft_guard_image_identity()
returns trigger
language plpgsql
as $$
begin
  if new.id <> old.id
     or new.project_id <> old.project_id
     or new.firebase_uid <> old.firebase_uid then
    raise exception 'image identity is immutable' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists projects_identity_guard on public.projects;
create trigger projects_identity_guard
  before update on public.projects
  for each row execute function public.stillcraft_guard_project_identity();

drop trigger if exists project_images_identity_guard on public.project_images;
create trigger project_images_identity_guard
  before update on public.project_images
  for each row execute function public.stillcraft_guard_image_identity();

-- ---------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------

alter table public.projects enable row level security;
alter table public.projects force row level security;
alter table public.project_images enable row level security;
alter table public.project_images force row level security;

drop policy if exists "projects_select_own" on public.projects;
drop policy if exists "projects_insert_own" on public.projects;
drop policy if exists "projects_update_own" on public.projects;
drop policy if exists "projects_delete_own" on public.projects;

create policy "projects_select_own"
  on public.projects for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "projects_insert_own"
  on public.projects for insert to authenticated
  with check (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "projects_update_own"
  on public.projects for update to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'))
  with check (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "projects_delete_own"
  on public.projects for delete to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

drop policy if exists "project_images_select_own" on public.project_images;
drop policy if exists "project_images_insert_own" on public.project_images;
drop policy if exists "project_images_update_own" on public.project_images;
drop policy if exists "project_images_delete_own" on public.project_images;

create policy "project_images_select_own"
  on public.project_images for select to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "project_images_insert_own"
  on public.project_images for insert to authenticated
  with check (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "project_images_update_own"
  on public.project_images for update to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'))
  with check (firebase_uid = (select auth.jwt() ->> 'sub'));

create policy "project_images_delete_own"
  on public.project_images for delete to authenticated
  using (firebase_uid = (select auth.jwt() ->> 'sub'));

-- ---------------------------------------------------------------------------
-- Column privileges
--
-- UPDATE is granted on all columns because PostgREST upsert rewrites the whole
-- payload on conflict. The triggers above keep identity columns immutable and
-- RLS keeps rows scoped to the JWT subject.
-- ---------------------------------------------------------------------------

revoke all on public.projects from anon, authenticated;
revoke all on public.project_images from anon, authenticated;

grant select, insert, delete on public.projects to authenticated;
grant update on public.projects to authenticated;

grant select, insert, delete on public.project_images to authenticated;
grant update on public.project_images to authenticated;

grant all on public.projects to service_role;
grant all on public.project_images to service_role;

-- ---------------------------------------------------------------------------
-- Private storage bucket
--
-- Objects always live under: <firebase_uid>/projects/<project_id>/<kind>/<file>
-- Objects are never public. Reads use short-lived signed URLs created with the
-- caller's JWT, so storage RLS is enforced for signing as well.
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'project-media',
  'project-media',
  false,
  26214400, -- 25 MiB, matching the client validation
  array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif']
)
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "project_media_select_own" on storage.objects;
drop policy if exists "project_media_insert_own" on storage.objects;
drop policy if exists "project_media_update_own" on storage.objects;
drop policy if exists "project_media_delete_own" on storage.objects;

create policy "project_media_select_own"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'project-media'
    and (storage.foldername(name))[1] = (select auth.jwt() ->> 'sub')
  );

create policy "project_media_insert_own"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'project-media'
    and (storage.foldername(name))[1] = (select auth.jwt() ->> 'sub')
    and (storage.foldername(name))[2] = 'projects'
    and exists (
      select 1
      from public.projects p
      where p.id = (storage.foldername(name))[3]
        and p.firebase_uid = (select auth.jwt() ->> 'sub')
    )
  );

create policy "project_media_update_own"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'project-media'
    and (storage.foldername(name))[1] = (select auth.jwt() ->> 'sub')
  )
  with check (
    bucket_id = 'project-media'
    and (storage.foldername(name))[1] = (select auth.jwt() ->> 'sub')
    and (storage.foldername(name))[2] = 'projects'
    and exists (
      select 1
      from public.projects p
      where p.id = (storage.foldername(name))[3]
        and p.firebase_uid = (select auth.jwt() ->> 'sub')
    )
  );

-- Delete only checks the owner prefix: project deletion removes database rows
-- first, then best-effort storage cleanup. A stricter project-exists check
-- would make that cleanup impossible after the cascade.
create policy "project_media_delete_own"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'project-media'
    and (storage.foldername(name))[1] = (select auth.jwt() ->> 'sub')
  );
