-- Cosmic Chat: profile avatar storage
-- Run once in Supabase Dashboard -> SQL Editor.
-- Public read is intentional so profile photos can appear to other users.
-- Writes and deletes are restricted to the authenticated user's own folder.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'cosmic-profile-avatars',
  'cosmic-profile-avatars',
  true,
  5242880,
  array['image/jpeg','image/png','image/webp','image/gif']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Cosmic profile avatars are publicly readable" on storage.objects;
create policy "Cosmic profile avatars are publicly readable"
on storage.objects for select
to public
using (bucket_id = 'cosmic-profile-avatars');

drop policy if exists "Users upload their own Cosmic profile avatar" on storage.objects;
create policy "Users upload their own Cosmic profile avatar"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'cosmic-profile-avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Users update their own Cosmic profile avatar" on storage.objects;
create policy "Users update their own Cosmic profile avatar"
on storage.objects for update
to authenticated
using (
  bucket_id = 'cosmic-profile-avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'cosmic-profile-avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Users delete their own Cosmic profile avatar" on storage.objects;
create policy "Users delete their own Cosmic profile avatar"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'cosmic-profile-avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
);

-- Enable profile UPDATE events for live avatar/name changes when Realtime is available.
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'profiles'
  ) then
    alter publication supabase_realtime add table public.profiles;
  end if;
exception
  when undefined_object then
    raise notice 'supabase_realtime publication is not present; enable Realtime for public.profiles in the dashboard.';
end $$;
