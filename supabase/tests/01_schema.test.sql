-- Structural guarantees: RLS everywhere, nothing readable anonymously.
begin;
create extension if not exists pgtap with schema extensions;
select no_plan();

select ok(
  (select bool_and(c.relrowsecurity) from pg_class c
   join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r'),
  'every public table has RLS enabled'
);

select is(
  (select count(*)::int from information_schema.role_table_grants
   where table_schema = 'public' and grantee = 'anon'),
  0,
  'anon has no table privileges in public'
);

select ok(
  not exists (select 1 from information_schema.schemata where schema_name = 'private')
  or not has_schema_privilege('anon', 'private', 'usage'),
  'anon cannot use the private schema'
);

select is(
  (select public from storage.buckets where id = 'media'),
  false,
  'media bucket is private'
);

select ok(
  not has_function_privilege('anon', 'public.accept_invite(text)', 'execute'),
  'anon cannot call accept_invite'
);
select ok(
  not has_function_privilege('anon', 'public.create_invite()', 'execute'),
  'anon cannot call create_invite'
);
select ok(
  has_function_privilege('authenticated', 'public.create_invite()', 'execute'),
  'authenticated can call create_invite'
);

-- Server-owned columns are not client-writable.
select ok(not has_column_privilege('authenticated', 'public.couples', 'premium_until', 'update'), 'premium_until not client-writable');
select ok(not has_column_privilege('authenticated', 'public.couples', 'streak_count', 'update'), 'streak_count not client-writable');
select ok(not has_column_privilege('authenticated', 'public.couples', 'status', 'update'), 'couple status not client-writable');
select ok(not has_column_privilege('authenticated', 'public.posts', 'sender_id', 'insert'), 'sender_id comes from auth.uid()');
select ok(not has_column_privilege('authenticated', 'public.posts', 'created_at', 'insert'), 'created_at is server time');
select ok(has_column_privilege('authenticated', 'public.couples', 'relationship_start', 'update'), 'members can set the start date');

set local role anon;
select throws_ok('select * from public.profiles', '42501', null, 'anon cannot read profiles');
select throws_ok('select * from public.posts', '42501', null, 'anon cannot read posts');
reset role;

select * from finish();
rollback;
