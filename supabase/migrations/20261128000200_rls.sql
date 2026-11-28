-- Row level security and column privileges.
--
-- Principles (CLAUDE.md §4.4):
-- * A user only sees data of the couple they are a member of. Shared content (posts)
--   is visible only while the couple is active.
-- * Rows that encode trust (couples, invites, devices) are created by security-definer
--   RPCs, never by direct inserts.
-- * Columns the server owns (premium, streak, timestamps) are not writable by clients:
--   table-level UPDATE is revoked and only specific columns are granted.

-- ---------------------------------------------------------------------------
-- Helper functions (security definer: they read couples without triggering RLS recursion)
-- ---------------------------------------------------------------------------

-- The caller's pending or active couple.
create function private.open_couple_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select c.id
  from public.couples c
  where c.status <> 'ended'
    and (c.user_a = (select auth.uid()) or c.user_b = (select auth.uid()))
  limit 1;
$$;

-- The caller's active couple (both partners joined).
create function private.active_couple_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select c.id
  from public.couples c
  where c.status = 'active'
    and (c.user_a = (select auth.uid()) or c.user_b = (select auth.uid()))
  limit 1;
$$;

-- The caller's partner in the active couple.
create function private.partner_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select case when c.user_a = (select auth.uid()) then c.user_b else c.user_a end
  from public.couples c
  where c.status = 'active'
    and (c.user_a = (select auth.uid()) or c.user_b = (select auth.uid()))
  limit 1;
$$;

revoke all on function private.open_couple_id() from public;
revoke all on function private.active_couple_id() from public;
revoke all on function private.partner_id() from public;
grant execute on function private.open_couple_id() to authenticated;
grant execute on function private.active_couple_id() to authenticated;
grant execute on function private.partner_id() to authenticated;

-- ---------------------------------------------------------------------------
-- Enable RLS and reset privileges (Supabase grants ALL to anon/authenticated by default)
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.couples enable row level security;
alter table public.invites enable row level security;
alter table public.posts enable row level security;
alter table public.devices enable row level security;

revoke all on public.profiles, public.couples, public.invites, public.posts, public.devices from anon, authenticated;

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------

grant select on public.profiles to authenticated;
grant insert (id, display_name, avatar_path, locale) on public.profiles to authenticated;
grant update (display_name, avatar_path, locale) on public.profiles to authenticated;

create policy "profiles: read own and partner"
  on public.profiles for select to authenticated
  using (id = (select auth.uid()) or id = (select private.partner_id()));

create policy "profiles: create own"
  on public.profiles for insert to authenticated
  with check (id = (select auth.uid()));

create policy "profiles: update own"
  on public.profiles for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- couples
-- ---------------------------------------------------------------------------

grant select on public.couples to authenticated;
grant update (relationship_start, timezone) on public.couples to authenticated;

create policy "couples: members read open couple"
  on public.couples for select to authenticated
  using (
    status <> 'ended'
    and (user_a = (select auth.uid()) or user_b = (select auth.uid()))
  );

create policy "couples: members edit start date and time zone"
  on public.couples for update to authenticated
  using (
    status <> 'ended'
    and (user_a = (select auth.uid()) or user_b = (select auth.uid()))
  )
  with check (
    status <> 'ended'
    and (user_a = (select auth.uid()) or user_b = (select auth.uid()))
  );

-- ---------------------------------------------------------------------------
-- invites (created and redeemed only through RPCs)
-- ---------------------------------------------------------------------------

grant select on public.invites to authenticated;

create policy "invites: inviter reads own"
  on public.invites for select to authenticated
  using (inviter_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- posts
-- ---------------------------------------------------------------------------

grant select, delete on public.posts to authenticated;
-- sender_id is filled by its default (auth.uid()); created_at/opened_at are server-set.
grant insert (id, couple_id, kind, media_path, thumb_path, caption, note_style, is_surprise)
  on public.posts to authenticated;
grant update (opened_at) on public.posts to authenticated;

create policy "posts: members read"
  on public.posts for select to authenticated
  using (couple_id = (select private.active_couple_id()));

create policy "posts: members send"
  on public.posts for insert to authenticated
  with check (
    couple_id = (select private.active_couple_id())
    and sender_id = (select auth.uid())
  );

-- Only the recipient marks a post as opened (surprise reveal).
create policy "posts: recipient marks opened"
  on public.posts for update to authenticated
  using (
    couple_id = (select private.active_couple_id())
    and sender_id <> (select auth.uid())
  )
  with check (
    couple_id = (select private.active_couple_id())
    and sender_id <> (select auth.uid())
  );

create policy "posts: sender deletes own"
  on public.posts for delete to authenticated
  using (
    couple_id = (select private.active_couple_id())
    and sender_id = (select auth.uid())
  );

-- ---------------------------------------------------------------------------
-- devices (registered through register_device())
-- ---------------------------------------------------------------------------

grant select, delete on public.devices to authenticated;

create policy "devices: owner reads"
  on public.devices for select to authenticated
  using (user_id = (select auth.uid()));

create policy "devices: owner removes"
  on public.devices for delete to authenticated
  using (user_id = (select auth.uid()));
