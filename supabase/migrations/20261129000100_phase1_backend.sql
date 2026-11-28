-- Phase 1 backend: notification preference, ending a couple, and database webhooks
-- that call the Edge Functions (CLAUDE.md §4.3 step 2).
--
-- Webhook configuration lives in Vault, never in the repository:
--   select vault.create_secret('https://<ref>.supabase.co/functions/v1', 'edge_functions_url');
--   select vault.create_secret('<random string>', 'webhook_secret');
-- The same webhook secret is set on the functions:  supabase secrets set WEBHOOK_SECRET=...
-- Until both secrets exist the triggers do nothing (useful for local tests and CI).

create extension if not exists pg_net with schema extensions;

-- ---------------------------------------------------------------------------
-- Notification preference: show the photo / note text in the notification
-- (lock screen privacy). The widget updates either way.
-- ---------------------------------------------------------------------------

alter table public.profiles
  add column notification_preview boolean not null default true;

grant update (notification_preview) on public.profiles to authenticated;

-- ---------------------------------------------------------------------------
-- Ending a couple (CLAUDE.md §6.4)
-- ---------------------------------------------------------------------------

-- Ends the user's active couple (deleting shared posts) or cancels a pending one.
-- Returns the affected couple id, or null when the user had no open couple.
-- Storage files are removed by the on-couple-updated function (SQL cannot delete
-- Storage objects), which the trigger below calls.
create function public.end_couple_for_user(p_user_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_couple public.couples;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_user_id::text, 0));

  select c.* into v_couple
  from public.couples c
  where c.status <> 'ended' and (c.user_a = p_user_id or c.user_b = p_user_id)
  for update;

  if not found then
    return null;
  end if;

  if v_couple.status = 'pending' then
    delete from public.couples c where c.id = v_couple.id; -- invites cascade
    return v_couple.id;
  end if;

  delete from public.posts p where p.couple_id = v_couple.id;
  update public.couples c set status = 'ended', ended_at = now() where c.id = v_couple.id;
  return v_couple.id;
end;
$$;

create function public.end_my_couple()
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  return public.end_couple_for_user(auth.uid());
end;
$$;

revoke all on function public.end_couple_for_user(uuid) from public, anon, authenticated;
grant execute on function public.end_couple_for_user(uuid) to service_role;

revoke all on function public.end_my_couple() from public, anon;
grant execute on function public.end_my_couple() to authenticated;

-- ---------------------------------------------------------------------------
-- Webhooks
-- ---------------------------------------------------------------------------

-- Posts the payload to an Edge Function after the transaction commits (pg_net is async).
-- Silently skips when Vault is not configured.
create function private.call_edge_function(p_function text, p_payload jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_base_url text;
  v_secret text;
begin
  select ds.decrypted_secret into v_base_url from vault.decrypted_secrets ds where ds.name = 'edge_functions_url';
  select ds.decrypted_secret into v_secret from vault.decrypted_secrets ds where ds.name = 'webhook_secret';
  if v_base_url is null or v_secret is null then
    return;
  end if;

  perform net.http_post(
    url := rtrim(v_base_url, '/') || '/' || p_function,
    body := p_payload,
    headers := jsonb_build_object('Content-Type', 'application/json', 'X-Webhook-Secret', v_secret),
    timeout_milliseconds := 10000
  );
end;
$$;

revoke all on function private.call_edge_function(text, jsonb) from public, authenticated;

create function private.on_post_inserted()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.call_edge_function('on-post-created', jsonb_build_object('post_id', new.id));
  return null;
end;
$$;

create trigger posts_notify_partner
  after insert on public.posts
  for each row execute function private.on_post_inserted();

create function private.on_couple_changed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if old.status = 'pending' and new.status = 'active' then
      perform private.call_edge_function('on-couple-updated', jsonb_build_object(
        'event', 'partner_joined', 'couple_id', new.id, 'user_ids', jsonb_build_array(new.user_a, new.user_b)
      ));
    elsif old.status = 'active' and new.status = 'ended' then
      perform private.call_edge_function('on-couple-updated', jsonb_build_object(
        'event', 'ended', 'couple_id', new.id, 'user_ids', jsonb_build_array(new.user_a, new.user_b)
      ));
    end if;
  elsif tg_op = 'DELETE' and old.status = 'active' then
    -- An active couple disappeared without being ended first (account deleted elsewhere).
    perform private.call_edge_function('on-couple-updated', jsonb_build_object(
      'event', 'ended', 'couple_id', old.id, 'user_ids', jsonb_build_array(old.user_a, old.user_b)
    ));
  end if;
  return null;
end;
$$;

create trigger couples_notify_members
  after update of status or delete on public.couples
  for each row execute function private.on_couple_changed();
