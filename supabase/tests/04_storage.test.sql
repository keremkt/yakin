-- Storage policies on the private media bucket.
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

-- The Storage API sets this flag for deletes it performs; tests act like the API here.
set local storage.allow_delete_query = 'true';

create temp table ctx (key text primary key, value text);
grant all on ctx to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
insert into ctx select 'couple', couple_id::text from public.create_invite();
insert into ctx select 'code', code from public.create_invite();

-- Before pairing, A cannot upload couple media.
select throws_ok(format($$
  insert into storage.objects (bucket_id, name, owner_id) values ('media', 'couples/%s/posts/p0/full.jpg', auth.uid()::text)
$$, (select value from ctx where key = 'couple')), '42501', null, 'no uploads to a pending couple');

set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';
select ok(public.accept_invite((select value from ctx where key = 'code')) ? 'couple_id', 'A and B paired');

-- A uploads to the couple folder ---------------------------------------------
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
select lives_ok(format($$
  insert into storage.objects (bucket_id, name, owner_id) values ('media', 'couples/%s/posts/p1/full.jpg', auth.uid()::text)
$$, (select value from ctx where key = 'couple')), 'member uploads couple media');

select throws_ok($$
  insert into storage.objects (bucket_id, name, owner_id) values ('media', 'couples/00000000-0000-0000-0000-000000000000/x.jpg', auth.uid()::text)
$$, '42501', null, 'cannot upload into another couple folder');

select throws_ok($$
  insert into storage.objects (bucket_id, name, owner_id) values ('media', 'elsewhere/x.jpg', auth.uid()::text)
$$, '42501', null, 'cannot upload outside the known folders');

select lives_ok($$
  insert into storage.objects (bucket_id, name, owner_id) values ('media', 'users/aaaaaaaa-0000-0000-0000-000000000000/avatar.jpg', auth.uid()::text)
$$, 'user uploads own avatar');

select throws_ok($$
  insert into storage.objects (bucket_id, name, owner_id) values ('media', 'users/bbbbbbbb-0000-0000-0000-000000000000/avatar.jpg', auth.uid()::text)
$$, '42501', null, 'cannot upload someone else''s avatar');

-- B reads ---------------------------------------------------------------------
set local request.jwt.claims = '{"sub":"bbbbbbbb-0000-0000-0000-000000000000","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'media' and name like 'couples/' || (select value from ctx where key = 'couple') || '/%'), 1, 'partner sees couple media');
select is((select count(*)::int from storage.objects where name = 'users/aaaaaaaa-0000-0000-0000-000000000000/avatar.jpg'), 1, 'partner sees avatar');

delete from storage.objects where bucket_id = 'media' and name like 'couples/' || (select value from ctx where key = 'couple') || '/%';
reset role;
select is((select count(*)::int from storage.objects where name like 'couples/' || (select value from ctx where key = 'couple') || '/%'), 1, 'partner cannot delete the uploader''s file');
set local role authenticated;

-- C sees nothing --------------------------------------------------------------
set local request.jwt.claims = '{"sub":"cccccccc-0000-0000-0000-000000000000","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'media'), 0, 'outsider sees no media or avatars');

-- Anonymous users see nothing ------------------------------------------------
reset role;
set local role anon;
select is((select count(*)::int from storage.objects where bucket_id = 'media'), 0, 'anon sees nothing');
reset role;

-- Uploader deletes ------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub":"aaaaaaaa-0000-0000-0000-000000000000","role":"authenticated"}';
delete from storage.objects where bucket_id = 'media' and name like 'couples/' || (select value from ctx where key = 'couple') || '/%';
reset role;
select is((select count(*)::int from storage.objects where name like 'couples/' || (select value from ctx where key = 'couple') || '/%'), 0, 'uploader deletes own file');

select * from finish();
rollback;
