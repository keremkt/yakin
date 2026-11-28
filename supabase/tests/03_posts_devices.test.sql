-- Posts and devices: who can send, read, open and delete.
begin;
create extension if not exists pgtap with schema extensions;
select no_plan();

insert into auth.users (id, email, aud, role) values
  ('aaaaaaaa-0000-0000-0000-000000000000', 'a@test.local', 'authenticated', 'authenticated'),
  ('bbbbbbbb-0000-0000-0000-000000000000', 'b@test.local', 'authenticated', 'authenticated'),
  ('cccccccc-0000-0000-0000-000000000000', 'c@test.local', 'authenticated', 'authenticated'),
  ('dddddddd-0000-0000-0000-000000000000', 'd@test.local', 'authenticated', 'authenticated');
insert into public.profiles (id, display_name) values
  ('aaaaaaaa-0000-0000-0000-000000000000', 'Ayşe'),
  ('bbbbbbbb-0000-0000-0000-000000000000', 'Burak'),
  ('cccccccc-0000-0000-0000-000000000000', 'Cem'),
  ('dddddddd-0000-0000-0000-000000000000', 'Deniz');

create temp table ctx (key text primary key, value text);
grant all on ctx to authenticated;

-- Pair A and B; C is unpaired; D is waiting with a pending couple.
set local role authenticated;
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
insert into ctx select 'couple', couple_id::text from public.create_invite();
insert into ctx select 'code', code from public.create_invite();
set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';
select ok(public.accept_invite((select value from ctx where key = 'code')) ? 'couple_id', 'A and B paired');
set local request.jwt.claims = '{"sub":"dddddddd-0000-0000-0000-000000000000","role":"authenticated"}';
insert into ctx select 'd_couple', couple_id::text from public.create_invite();

-- A sends ---------------------------------------------------------------------
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
insert into ctx values ('photo', '10000000-0000-0000-0000-000000000001');

select lives_ok(format($$
  insert into public.posts (id, couple_id, kind, media_path, thumb_path, caption)
  values (%L, %L, 'photo', 'couples/%s/posts/p1/full.jpg', 'couples/%s/posts/p1/thumb.jpg', 'kahve ☕️')
$$, (select value from ctx where key = 'photo'), (select value from ctx where key = 'couple'),
    (select value from ctx where key = 'couple'), (select value from ctx where key = 'couple')),
  'member sends a photo');
select is((select sender_id from public.posts where id = (select value::uuid from ctx where key = 'photo')),
  'aaaaaaaa-0000-0000-0000-000000000000'::uuid, 'sender_id is the caller');

select lives_ok(format($$
  insert into public.posts (couple_id, kind, caption, note_style) values (%L, 'note', 'Akşam ararım 🌙', 'sage')
$$, (select value from ctx where key = 'couple')), 'member sends a note');

select throws_ok(format($$
  insert into public.posts (couple_id, sender_id, kind, caption) values (%L, 'bbbbbbbb-0000-0000-0000-000000000000', 'note', 'spoof')
$$, (select value from ctx where key = 'couple')), '42501', null, 'cannot send as the partner');

select throws_ok(format($$
  insert into public.posts (couple_id, kind, caption) values (%L, 'note', 'hi')
$$, (select value from ctx where key = 'd_couple')), '42501', null, 'cannot post into another couple');

select throws_ok(format($$
  insert into public.posts (couple_id, kind, caption, media_path, thumb_path) values (%L, 'note', 'x', 'couples/%s/a.jpg', 'couples/%s/b.jpg')
$$, (select value from ctx where key = 'couple'), (select value from ctx where key = 'couple'), (select value from ctx where key = 'couple')),
  '23514', null, 'notes carry no media');

select throws_ok(format($$
  insert into public.posts (couple_id, kind, caption) values (%L, 'note', '   ')
$$, (select value from ctx where key = 'couple')), '23514', null, 'blank notes are rejected');

select throws_ok(format($$
  insert into public.posts (couple_id, kind, media_path, thumb_path, caption)
  values (%L, 'photo', 'couples/%s/x.jpg', 'couples/%s/y.jpg', repeat('a', 41))
$$, (select value from ctx where key = 'couple'), (select value from ctx where key = 'couple'), (select value from ctx where key = 'couple')),
  '23514', null, 'photo captions are at most 40 characters');

select throws_ok(format($$
  insert into public.posts (couple_id, kind, media_path, thumb_path) values (%L, 'photo', 'couples/%s/x.jpg', 'couples/other/y.jpg')
$$, (select value from ctx where key = 'couple'), (select value from ctx where key = 'couple')),
  '23514', null, 'media must live in the couple folder');

select throws_ok(format($$
  insert into public.posts (couple_id, kind, media_path, thumb_path) values (%L, 'photo', null, null)
$$, (select value from ctx where key = 'couple')), '23514', null, 'photos need media and a thumbnail');

select throws_ok(format($$
  update public.posts set caption = 'edited' where id = %L
$$, (select value from ctx where key = 'photo')), '42501', null, 'posts are immutable for clients');

-- The sender cannot mark own post opened (no error, no rows).
update public.posts set opened_at = now() where id = (select value::uuid from ctx where key = 'photo');
select is((select opened_at from public.posts where id = (select value::uuid from ctx where key = 'photo')), null, 'sender cannot mark own post opened');

-- B reads and opens -----------------------------------------------------------
set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';
select is((select count(*)::int from public.posts), 2, 'partner reads both posts');
update public.posts set opened_at = '2000-01-01' where id = (select value::uuid from ctx where key = 'photo');
select ok((select opened_at > now() - interval '1 minute' from public.posts where id = (select value::uuid from ctx where key = 'photo')),
  'opened_at is set to server time, not the client value');
reset role;
update public.posts set opened_at = '2000-01-01' where id = (select value::uuid from ctx where key = 'photo');
select ok((select opened_at > '2001-01-01' from public.posts where id = (select value::uuid from ctx where key = 'photo')),
  'opened_at cannot be changed once set');
set local role authenticated;
set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';

delete from public.posts where id = (select value::uuid from ctx where key = 'photo');
select is((select count(*)::int from public.posts where id = (select value::uuid from ctx where key = 'photo')), 1, 'partner cannot delete the sender''s post');

-- Outsiders and waiting users -------------------------------------------------
set local request.jwt.claims = '{"sub":"cccccccc-0000-0000-0000-000000000000","role":"authenticated"}';
select is((select count(*)::int from public.posts), 0, 'outsider reads no posts');

set local request.jwt.claims = '{"sub":"dddddddd-0000-0000-0000-000000000000","role":"authenticated"}';
select throws_ok(format($$
  insert into public.posts (couple_id, kind, caption) values (%L, 'note', 'hello?')
$$, (select value from ctx where key = 'd_couple')), '42501', null, 'cannot post before the partner joins');

-- Sender deletes --------------------------------------------------------------
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
delete from public.posts where id = (select value::uuid from ctx where key = 'photo');
select is((select count(*)::int from public.posts where id = (select value::uuid from ctx where key = 'photo')), 0, 'sender deletes own post');

-- Ended couples hide shared content -------------------------------------------
reset role;
update public.couples set status = 'ended', ended_at = now() where id = (select value::uuid from ctx where key = 'couple');
set local role authenticated;
set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';
select is((select count(*)::int from public.posts), 0, 'posts are hidden after the couple ends');
select is((select count(*)::int from public.couples), 0, 'ended couple is hidden');
select is((select count(*)::int from public.profiles), 1, 'former partner profile is hidden');

-- Devices ---------------------------------------------------------------------
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
select lives_ok($$select public.register_device(repeat('ab', 32), 'sandbox', 'widget-token', '0.1.0', 'tr')$$, 'register a device');
select lives_ok($$select public.register_device(upper(repeat('ab', 32)), 'sandbox', null, '0.1.1', 'tr')$$, 're-registering is idempotent');
select is((select count(*)::int from public.devices), 1, 'one row per token');
select is((select app_version from public.devices), '0.1.1', 'device info updated');
select throws_ok($$select public.register_device('not-a-token', 'sandbox')$$, '23514', null, 'malformed tokens are rejected');
select throws_ok($$insert into public.devices (user_id, apns_token) values (auth.uid(), repeat('cd', 32))$$, '42501', null, 'devices are not inserted directly');

-- Same phone, different account: the token moves.
set local request.jwt.claims = '{"sub":"cccccccc-0000-0000-0000-000000000000","role":"authenticated"}';
select lives_ok($$select public.register_device(repeat('ab', 32), 'production')$$, 'another account registers the same token');
select is((select count(*)::int from public.devices), 1, 'new owner sees the device');
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
select is((select count(*)::int from public.devices), 0, 'previous owner no longer has it');

select * from finish();
rollback;
