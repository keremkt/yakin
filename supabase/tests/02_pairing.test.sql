-- Invite and pairing flow: create_invite / accept_invite and couple visibility.
begin;
create extension if not exists pgtap with schema extensions;
select no_plan();

-- Users: A (inviter), B (joiner), C (outsider), D (joiner with own pending invite), E (inviter), F/G (expiry)
insert into auth.users (id, email, aud, role) values
  ('aaaaaaaa-0000-0000-0000-000000000000', 'a@test.local', 'authenticated', 'authenticated'),
  ('bbbbbbbb-0000-0000-0000-000000000000', 'b@test.local', 'authenticated', 'authenticated'),
  ('cccccccc-0000-0000-0000-000000000000', 'c@test.local', 'authenticated', 'authenticated'),
  ('dddddddd-0000-0000-0000-000000000000', 'd@test.local', 'authenticated', 'authenticated'),
  ('eeeeeeee-0000-0000-0000-000000000000', 'e@test.local', 'authenticated', 'authenticated'),
  ('ffffffff-0000-0000-0000-000000000000', 'f@test.local', 'authenticated', 'authenticated'),
  ('99999999-0000-0000-0000-000000000000', 'g@test.local', 'authenticated', 'authenticated');

create temp table ctx (key text primary key, value text);
grant all on ctx to authenticated;

-- Profiles are created by each user for themselves.
set local role authenticated;
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
select lives_ok($$insert into public.profiles (id, display_name) values ('aaaaaaaa-0000-0000-0000-000000000000', 'Ayşe')$$, 'user creates own profile');
select throws_ok(
  $$insert into public.profiles (id, display_name) values ('cccccccc-0000-0000-0000-000000000000', 'Fake')$$,
  '42501', null, 'user cannot create a profile for someone else'
);
reset role;
insert into public.profiles (id, display_name) values
  ('bbbbbbbb-0000-0000-0000-000000000000', 'Burak'),
  ('cccccccc-0000-0000-0000-000000000000', 'Cem'),
  ('dddddddd-0000-0000-0000-000000000000', 'Deniz'),
  ('eeeeeeee-0000-0000-0000-000000000000', 'Elif'),
  ('ffffffff-0000-0000-0000-000000000000', 'Fatma'),
  ('99999999-0000-0000-0000-000000000000', 'Gökhan');

-- A creates an invite ---------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';

insert into ctx select 'a_code', code from public.create_invite();
select matches((select value from ctx where key = 'a_code'), '^[A-HJ-NP-Z2-9]{6}$', 'invite code uses the safe alphabet');
select is((select code from public.create_invite()), (select value from ctx where key = 'a_code'), 'resending returns the same code');
select is((select count(*)::int from public.couples), 1, 'inviter sees the pending couple');
select is((select status::text from public.couples), 'pending', 'couple is pending');

select lives_ok($$update public.couples set relationship_start = date '2024-02-14'$$, 'inviter sets the start date while waiting');
select throws_ok($$update public.couples set streak_count = 99$$, '42501', null, 'streak is not client-writable');
select throws_ok($$update public.couples set premium_until = now() + interval '1 year'$$, '42501', null, 'premium is not client-writable');
select throws_ok($$update public.couples set relationship_start = current_date + 30$$, '23514', null, 'start date cannot be in the future');
select throws_ok($$update public.couples set timezone = 'Mars/Base'$$, '23514', null, 'time zone must be valid');
select throws_ok($$insert into public.couples (user_a) values ('aaaaaaaa-0000-0000-0000-000000000000')$$, '42501', null, 'couples are not inserted directly');
select throws_ok($$insert into public.invites (code, inviter_id, couple_id) values ('ABCDEF', auth.uid(), gen_random_uuid())$$, '42501', null, 'invites are not inserted directly');

select is((select (public.accept_invite((select value from ctx where key = 'a_code')))->>'error'), 'own_invite', 'cannot accept own invite');

-- B cannot see A's data -------------------------------------------------------
set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';
select is((select count(*)::int from public.couples), 0, 'outsider sees no couple');
select is((select count(*)::int from public.invites), 0, 'outsider sees no invites');
select is((select count(*)::int from public.profiles), 1, 'before pairing only own profile is visible');

select is((public.accept_invite('ZZZZZZ'))->>'error', 'invite_not_found', 'unknown code');

-- B joins with a sloppy but valid spelling of the code.
insert into ctx values ('b_result', public.accept_invite(lower(substr((select value from ctx where key = 'a_code'), 1, 3)) || '-' || substr((select value from ctx where key = 'a_code'), 4))::text);
select ok((select value::jsonb ? 'couple_id' from ctx where key = 'b_result'), 'B joins with a lower-case, dashed code');
select is((select status::text from public.couples), 'active', 'couple is active');
select is((select relationship_start from public.couples), date '2024-02-14', 'start date kept');
select is((select count(*)::int from public.profiles), 2, 'B sees own and partner profile');
select is((select display_name from public.profiles where id = 'aaaaaaaa-0000-0000-0000-000000000000'), 'Ayşe', 'B reads A''s name');
select throws_ok($$select * from public.create_invite()$$, 'P0001', 'already_paired', 'paired user cannot create a new invite');

-- A sees B now ------------------------------------------------------------------
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
select is((select user_b from public.couples), 'bbbbbbbb-0000-0000-0000-000000000000'::uuid, 'A sees B as partner');
select is((select used_by from public.invites), 'bbbbbbbb-0000-0000-0000-000000000000'::uuid, 'invite marked used');

-- C cannot reuse the code -----------------------------------------------------
set local request.jwt.claims = '{"sub":"cccccccc-0000-0000-0000-000000000000","role":"authenticated"}';
select is((public.accept_invite((select value from ctx where key = 'a_code')))->>'error', 'invite_used', 'used code is rejected');
select is((select count(*)::int from public.profiles), 1, 'outsider sees only own profile');
select is((select count(*)::int from public.couples), 0, 'outsider sees no couple');

-- Brute force protection: C already has 1 failure; 9 more reach the limit.
select is(
  (select count(*)::int from generate_series(1, 9) g where (public.accept_invite('AAAAA' || g::text))->>'error' = 'invite_not_found'),
  9, 'failures up to the limit are reported normally'
);
select is((public.accept_invite('ANYTHING'))->>'error', 'rate_limited', 'further attempts are rate limited');

-- Joiner who started their own invite keeps their start date ---------------------
set local request.jwt.claims = '{"sub":"eeeeeeee-0000-0000-0000-000000000000","role":"authenticated"}';
insert into ctx select 'e_code', code from public.create_invite();

set local request.jwt.claims = '{"sub":"dddddddd-0000-0000-0000-000000000000","role":"authenticated"}';
insert into ctx select 'd_code', code from public.create_invite();
update public.couples set relationship_start = date '2023-09-01';
select ok((public.accept_invite((select value from ctx where key = 'e_code'))) ? 'couple_id', 'D joins E');
select is((select count(*)::int from public.couples), 1, 'D''s own pending couple is gone');
select is((select user_a from public.couples), 'eeeeeeee-0000-0000-0000-000000000000'::uuid, 'D is in E''s couple');
select is((select relationship_start from public.couples), date '2023-09-01', 'D''s start date carried over');

reset role;
select is((select count(*)::int from public.invites where code = (select value from ctx where key = 'd_code')), 0, 'D''s old invite was removed');

-- Expired invites ---------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"ffffffff-0000-0000-0000-000000000000","role":"authenticated"}';
insert into ctx select 'f_code', code from public.create_invite();
reset role;
update public.invites set expires_at = now() - interval '1 minute' where code = (select value from ctx where key = 'f_code');
set local role authenticated;
set local request.jwt.claims = '{"sub":"99999999-0000-0000-0000-000000000000","role":"authenticated"}';
select is((public.accept_invite((select value from ctx where key = 'f_code')))->>'error', 'invite_expired', 'expired code is rejected');

set local request.jwt.claims = '{"sub":"ffffffff-0000-0000-0000-000000000000","role":"authenticated"}';
select isnt((select code from public.create_invite()), (select value from ctx where key = 'f_code'), 'a fresh code replaces an expired one');

-- One open couple per user is enforced even for privileged writes ----------------
reset role;
select throws_ok(
  $$insert into public.couples (user_a) values ('aaaaaaaa-0000-0000-0000-000000000000')$$,
  '23505', 'user_already_in_couple', 'a paired user cannot be put in a second couple'
);

select * from finish();
rollback;
