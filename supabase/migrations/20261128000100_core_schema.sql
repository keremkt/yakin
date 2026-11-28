-- Yakın core schema: the Phase 1 tables (CLAUDE.md §4.4).
--
-- Deviations from the sketch in CLAUDE.md, on purpose:
-- * couples.status has a 'pending' state: the inviter's couple row exists before the
--   partner joins, so the relationship start date and the "together N days" counter
--   work while waiting (§6.2). user_b is null exactly while pending.
-- * invites.couple_id links a code to that pending couple.
-- * devices has its own id, a unique apns_token and the APNs environment (sandbox or
--   production), which the push sender needs to pick the APNs host.
-- * Note text is stored in posts.caption (1–280 chars for notes, ≤ 40 for photo captions).

-- Internal helpers live in a schema that PostgREST does not expose.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Types
-- ---------------------------------------------------------------------------

create type public.couple_status as enum ('pending', 'active', 'ended');
create type public.post_kind as enum ('photo', 'note', 'doodle');
create type public.apns_environment as enum ('sandbox', 'production');

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create function private.is_valid_timezone(tz text)
returns boolean
language plpgsql
stable
set search_path = ''
as $$
begin
  perform now() at time zone tz;
  return true;
exception when others then
  return false;
end;
$$;

create function private.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(btrim(display_name)) between 1 and 40),
  avatar_path text check (avatar_path is null or avatar_path like 'users/' || id::text || '/%'),
  locale text not null default 'tr' check (locale in ('tr', 'en')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger profiles_touch_updated_at
  before update on public.profiles
  for each row execute function private.touch_updated_at();

-- ---------------------------------------------------------------------------
-- couples
-- ---------------------------------------------------------------------------

create table public.couples (
  id uuid primary key default gen_random_uuid(),
  user_a uuid not null references public.profiles (id) on delete cascade,
  user_b uuid references public.profiles (id) on delete cascade,
  status public.couple_status not null default 'pending',
  -- Allow "today" in time zones ahead of the server.
  relationship_start date check (relationship_start between date '1950-01-01' and current_date + 1),
  -- Shared day boundary for counters and streaks.
  timezone text not null default 'Europe/Istanbul' check (private.is_valid_timezone(timezone)),
  premium_until timestamptz,
  premium_source text,
  streak_count integer not null default 0 check (streak_count >= 0),
  streak_last_day date,
  paired_at timestamptz,
  ended_at timestamptz,
  created_at timestamptz not null default now(),
  constraint couples_distinct_members check (user_a <> user_b),
  constraint couples_pending_has_no_partner check ((status = 'pending') = (user_b is null)),
  constraint couples_ended_at_matches_status check ((status = 'ended') = (ended_at is not null))
);

create index couples_user_a_idx on public.couples (user_a) where status <> 'ended';
create index couples_user_b_idx on public.couples (user_b) where status <> 'ended';

-- A user belongs to at most one pending or active couple.
create function private.ensure_single_open_couple()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status <> 'ended' and exists (
    select 1
    from public.couples c
    where c.id <> new.id
      and c.status <> 'ended'
      and (c.user_a in (new.user_a, new.user_b) or c.user_b in (new.user_a, new.user_b))
  ) then
    raise exception 'user_already_in_couple' using errcode = '23505';
  end if;
  return new;
end;
$$;

create trigger couples_single_open_couple
  before insert or update of user_a, user_b, status on public.couples
  for each row execute function private.ensure_single_open_couple();

-- ---------------------------------------------------------------------------
-- invites
-- ---------------------------------------------------------------------------

create table public.invites (
  -- 6 characters from a 32-symbol alphabet without look-alikes (no I, O, 0, 1).
  code text primary key check (code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  inviter_id uuid not null references public.profiles (id) on delete cascade,
  couple_id uuid not null references public.couples (id) on delete cascade,
  expires_at timestamptz not null default now() + interval '7 days',
  used_by uuid references public.profiles (id) on delete set null,
  used_at timestamptz,
  created_at timestamptz not null default now()
);

create index invites_inviter_idx on public.invites (inviter_id);
create index invites_couple_idx on public.invites (couple_id);

-- Failed code attempts, for brute-force protection in accept_invite().
create table private.invite_attempts (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

create index invite_attempts_user_time_idx on private.invite_attempts (user_id, created_at);

-- ---------------------------------------------------------------------------
-- posts
-- ---------------------------------------------------------------------------

create table public.posts (
  -- Clients generate the id before uploading, so Storage paths can contain it.
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id) on delete cascade,
  sender_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  kind public.post_kind not null,
  media_path text,
  thumb_path text,
  caption text,
  note_style text check (note_style in ('peach', 'butter', 'sage', 'sky', 'lilac')),
  is_surprise boolean not null default false,
  opened_at timestamptz,
  scheduled_for timestamptz, -- Phase 4 (Yakın+ scheduled notes)
  created_at timestamptz not null default now(),
  constraint posts_content_matches_kind check (
    case kind
      when 'note' then
        media_path is null and thumb_path is null
        and caption is not null and char_length(btrim(caption)) between 1 and 280
      else
        media_path is not null and thumb_path is not null
        and (caption is null or char_length(caption) <= 40)
    end
  ),
  constraint posts_paths_in_couple_folder check (
    (media_path is null or media_path like 'couples/' || couple_id::text || '/%')
    and (thumb_path is null or thumb_path like 'couples/' || couple_id::text || '/%')
  )
);

create index posts_couple_created_idx on public.posts (couple_id, created_at desc);
create index posts_sender_idx on public.posts (sender_id);

-- opened_at can be set once, to the server time.
create function private.posts_guard_opened_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.opened_at is not null then
    new.opened_at := old.opened_at;
  elsif new.opened_at is not null then
    new.opened_at := now();
  end if;
  return new;
end;
$$;

create trigger posts_guard_opened_at
  before update of opened_at on public.posts
  for each row execute function private.posts_guard_opened_at();

-- ---------------------------------------------------------------------------
-- devices
-- ---------------------------------------------------------------------------

create table public.devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  apns_token text not null unique check (apns_token ~ '^[0-9a-f]{64,200}$'),
  apns_environment public.apns_environment not null default 'production',
  -- iOS 26+ WidgetKit push token (CLAUDE.md §4.3 step 5).
  widget_push_token text,
  app_version text check (char_length(app_version) <= 32),
  locale text check (locale in ('tr', 'en')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index devices_user_idx on public.devices (user_id);

create trigger devices_touch_updated_at
  before update on public.devices
  for each row execute function private.touch_updated_at();
