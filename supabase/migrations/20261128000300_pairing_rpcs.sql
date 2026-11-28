-- Pairing and device registration RPCs.
--
-- These run as security definer because they touch rows the caller cannot see or write
-- directly (another user's invite, the couple row, a token registered by another account).
-- Each one validates auth.uid() itself.
--
-- Business errors from accept_invite() are returned as {"error": "<code>"} rather than
-- raised, so failed attempts are recorded for brute-force protection (a raised exception
-- would roll the record back). Client error codes:
--   not_authenticated, profile_missing, already_paired, rate_limited,
--   invite_not_found, invite_used, invite_expired, own_invite, inviter_unavailable

-- ---------------------------------------------------------------------------
-- create_invite(): returns the caller's current invite code, creating the pending couple
-- and a new code when needed. Calling it again ("resend invite") returns the same code
-- while it is valid, so links already shared keep working.
-- ---------------------------------------------------------------------------

create function public.create_invite()
returns table (code text, expires_at timestamptz, couple_id uuid)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid constant uuid := auth.uid();
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_couple public.couples;
  v_code text;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if not exists (select 1 from public.profiles p where p.id = v_uid) then
    raise exception 'profile_missing' using errcode = 'P0001';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_uid::text, 0));

  select c.* into v_couple
  from public.couples c
  where c.status <> 'ended' and (c.user_a = v_uid or c.user_b = v_uid)
  for update;

  if found and v_couple.status = 'active' then
    raise exception 'already_paired' using errcode = 'P0001';
  end if;

  if not found then
    insert into public.couples (user_a) values (v_uid) returning * into v_couple;
  end if;

  -- Reuse a valid code.
  select i.code into v_code
  from public.invites i
  where i.couple_id = v_couple.id and i.used_at is null and i.expires_at > now()
  order by i.created_at desc
  limit 1;

  if v_code is null then
    loop
      -- 6 random bytes; 256 is a multiple of 32, so the modulo keeps symbols uniform.
      -- Bytes 0–5 of a v4 UUID are fully random.
      select string_agg(substr(v_alphabet, 1 + get_byte(b.bytes, s.i) % 32, 1), '' order by s.i)
      into v_code
      from (select uuid_send(gen_random_uuid()) as bytes) b, generate_series(0, 5) as s(i);

      begin
        insert into public.invites (code, inviter_id, couple_id) values (v_code, v_uid, v_couple.id);
        exit;
      exception when unique_violation then
        -- Code taken (by an old invite); draw again.
      end;
    end loop;
  end if;

  return query
    select i.code, i.expires_at, i.couple_id from public.invites i where i.code = v_code;
end;
$$;

-- ---------------------------------------------------------------------------
-- accept_invite(code): joins the inviter's pending couple.
-- ---------------------------------------------------------------------------

create function public.accept_invite(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid constant uuid := auth.uid();
  -- Accept "abc 234", "ABC-234" etc.
  v_code constant text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  v_max_failures_per_hour constant integer := 10;
  v_invite public.invites;
  v_couple public.couples;
  v_own_start date;
  v_error text;
begin
  if v_uid is null then
    return jsonb_build_object('error', 'not_authenticated');
  end if;
  if not exists (select 1 from public.profiles p where p.id = v_uid) then
    return jsonb_build_object('error', 'profile_missing');
  end if;

  if (
    select count(*) from private.invite_attempts a
    where a.user_id = v_uid and a.created_at > now() - interval '1 hour'
  ) >= v_max_failures_per_hour then
    return jsonb_build_object('error', 'rate_limited');
  end if;

  select i.* into v_invite from public.invites i where i.code = v_code for update;

  v_error := case
    when not found then 'invite_not_found'
    when v_invite.used_at is not null then 'invite_used'
    when v_invite.expires_at <= now() then 'invite_expired'
  end;
  if v_error is not null then
    insert into private.invite_attempts (user_id) values (v_uid);
    return jsonb_build_object('error', v_error);
  end if;

  if v_invite.inviter_id = v_uid then
    return jsonb_build_object('error', 'own_invite');
  end if;

  -- Lock both users in a fixed order (no deadlock with a concurrent create_invite/accept).
  perform pg_advisory_xact_lock(hashtextextended(least(v_uid::text, v_invite.inviter_id::text), 0));
  perform pg_advisory_xact_lock(hashtextextended(greatest(v_uid::text, v_invite.inviter_id::text), 0));

  if exists (
    select 1 from public.couples c
    where c.status = 'active' and (c.user_a = v_uid or c.user_b = v_uid)
  ) then
    return jsonb_build_object('error', 'already_paired');
  end if;

  select c.* into v_couple from public.couples c where c.id = v_invite.couple_id for update;
  if not found or v_couple.status <> 'pending' then
    return jsonb_build_object('error', 'inviter_unavailable');
  end if;

  -- The joiner may have started their own invite; drop it but keep the start date they entered.
  delete from public.couples c
  where c.status = 'pending' and c.user_a = v_uid
  returning c.relationship_start into v_own_start;

  update public.couples c
  set user_b = v_uid,
      status = 'active',
      paired_at = now(),
      relationship_start = coalesce(c.relationship_start, v_own_start)
  where c.id = v_couple.id;

  update public.invites i set used_by = v_uid, used_at = now() where i.code = v_invite.code;

  return jsonb_build_object('couple_id', v_couple.id);
end;
$$;

-- ---------------------------------------------------------------------------
-- register_device(): upserts the caller's APNs token. A token that was registered by
-- another account on the same phone moves to the caller.
-- ---------------------------------------------------------------------------

create function public.register_device(
  p_apns_token text,
  p_apns_environment public.apns_environment,
  p_widget_push_token text default null,
  p_app_version text default null,
  p_locale text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid constant uuid := auth.uid();
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;

  insert into public.devices as d (user_id, apns_token, apns_environment, widget_push_token, app_version, locale)
  values (v_uid, lower(p_apns_token), p_apns_environment, p_widget_push_token, p_app_version, p_locale)
  on conflict (apns_token) do update
    set user_id = excluded.user_id,
        apns_environment = excluded.apns_environment,
        widget_push_token = excluded.widget_push_token,
        app_version = excluded.app_version,
        locale = excluded.locale
  returning d.id into v_id;

  return v_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges: callable by signed-in users only.
-- ---------------------------------------------------------------------------

revoke all on function public.create_invite() from public, anon;
revoke all on function public.accept_invite(text) from public, anon;
revoke all on function public.register_device(text, public.apns_environment, text, text, text) from public, anon;

grant execute on function public.create_invite() to authenticated;
grant execute on function public.accept_invite(text) to authenticated;
grant execute on function public.register_device(text, public.apns_environment, text, text, text) to authenticated;
