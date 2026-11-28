-- Phase 1: ending a couple, notification preference, webhook plumbing privileges.
begin;
create extension if not exists pgtap with schema extensions;
select no_plan();

insert into auth.users (id, email, aud, role) values
  ('aaaaaaaa-0000-0000-0000-000000000000', 'a@test.local', 'authenticated', 'authenticated'),
  ('bbbbbbbb-0000-0000-0000-000000000000', 'b@test.local', 'authenticated', 'authenticated'),
  ('cccccccc-0000-0000-0000-000000000000', 'c@test.local', 'authenticated', 'authenticated');
insert into public.profiles (id, display_name) values
  ('aaaaaaaa-0000-0000-0000-000000000000', 'Ayşe'),
  ('bbbbbbbb-0000-0000-0000-000000000000', 'Burak'),
  ('cccccccc-0000-0000-0000-000000000000', 'Cem');

create temp table ctx (key text primary key, value text);
grant all on ctx to authenticated;

select ok(not has_function_privilege('authenticated', 'public.end_couple_for_user(uuid)', 'execute'), 'clients cannot end someone else''s couple');
select ok(has_function_privilege('service_role', 'public.end_couple_for_user(uuid)', 'execute'), 'service role can end a couple');
select ok(not has_function_privilege('authenticated', 'private.call_edge_function(text, jsonb)', 'execute'), 'clients cannot call webhooks directly');
select ok(has_column_privilege('authenticated', 'public.profiles', 'notification_preview', 'update'), 'users can change their notification preference');

set local role authenticated;
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
select is(public.end_my_couple(), null, 'no couple: nothing to end');
select is((select notification_preview from public.profiles where id = auth.uid()), true, 'preview is on by default');
update public.profiles set notification_preview = false where id = auth.uid();
select is((select notification_preview from public.profiles where id = auth.uid()), false, 'preview can be turned off');

-- Cancelling a pending invite deletes the couple and its codes.
insert into ctx select 'pending', couple_id::text from public.create_invite();
select is(public.end_my_couple()::text, (select value from ctx where key = 'pending'), 'pending couple is cancelled');
select is((select count(*)::int from public.couples), 0, 'cancelled couple is gone');
select is((select count(*)::int from public.invites), 0, 'its invite is gone');

-- Ending an active couple.
insert into ctx select 'couple', couple_id::text from public.create_invite();
insert into ctx select 'code', code from public.create_invite();
set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';
select ok(public.accept_invite((select value from ctx where key = 'code')) ? 'couple_id', 'paired');
select lives_ok(format($$insert into public.posts (couple_id, kind, caption) values (%L, 'note', 'merhaba')$$, (select value from ctx where key = 'couple')), 'B posts');

set local request.jwt.claims = '{"sub":"cccccccc-0000-0000-0000-000000000000","role":"authenticated"}';
select is(public.end_my_couple(), null, 'an outsider cannot end the couple');

set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
select is(public.end_my_couple()::text, (select value from ctx where key = 'couple'), 'A ends the couple');
select is((select count(*)::int from public.couples), 0, 'ended couple is hidden from A');

reset role;
select is((select status::text from public.couples where id = (select value::uuid from ctx where key = 'couple')), 'ended', 'couple is marked ended');
select isnt((select ended_at from public.couples where id = (select value::uuid from ctx where key = 'couple')), null, 'ended_at is set');
select is((select count(*)::int from public.posts where couple_id = (select value::uuid from ctx where key = 'couple')), 0, 'shared posts are deleted');

-- Both can start over.
set local role authenticated;
set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';
select lives_ok($$select * from public.create_invite()$$, 'B can invite someone new after the end');

select * from finish();
rollback;
