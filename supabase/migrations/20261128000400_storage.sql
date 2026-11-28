-- Private media bucket (CLAUDE.md §4.4, §9).
--
-- Object names:
--   couples/<couple_id>/posts/<post_id>/full.jpg    full-size image
--   couples/<couple_id>/posts/<post_id>/thumb.jpg   widget thumbnail (~1000 px, < 200 KB)
--   users/<user_id>/avatar.jpg                      profile photo
--
-- Clients read through short-lived signed URLs; creating one requires SELECT on the object,
-- which these policies grant only to members of the active couple (or the avatar's owner and
-- their partner). Edge functions use the service role and bypass these policies.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('media', 'media', false, 10485760, array['image/jpeg', 'image/heic', 'image/png'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Couple media ----------------------------------------------------------------

create policy "media: couple members read"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = 'couples'
    and (storage.foldername(name))[2] = (select private.active_couple_id())::text
  );

create policy "media: couple members upload"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = 'couples'
    and (storage.foldername(name))[2] = (select private.active_couple_id())::text
  );

create policy "media: uploader deletes"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = 'couples'
    and (storage.foldername(name))[2] = (select private.active_couple_id())::text
    and owner_id = (select auth.uid())::text
  );

-- Avatars ---------------------------------------------------------------------

create policy "media: read own and partner avatar"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = 'users'
    and (
      (storage.foldername(name))[2] = (select auth.uid())::text
      or (storage.foldername(name))[2] = (select private.partner_id())::text
    )
  );

create policy "media: upload own avatar"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = 'users'
    and (storage.foldername(name))[2] = (select auth.uid())::text
  );

-- Upsert (replacing the avatar) needs UPDATE as well.
create policy "media: replace own avatar"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = 'users'
    and (storage.foldername(name))[2] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = 'users'
    and (storage.foldername(name))[2] = (select auth.uid())::text
  );

create policy "media: delete own avatar"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = 'users'
    and (storage.foldername(name))[2] = (select auth.uid())::text
  );
