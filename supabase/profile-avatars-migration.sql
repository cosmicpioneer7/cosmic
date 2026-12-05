-- Cosmic Chat: profile avatar storage migration
-- Run once in Supabase Dashboard -> SQL Editor.
-- Uses a separate public-read bucket; only the signed-in owner can upload,
-- replace, or delete files inside their own user-id folder.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'cosmic-profile-avatars',
  'cosmic-profile-avatars',
  true,
  5242880,
  array['image/jpeg','image/png','image/webp','image/gif']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Profile avatars are publicly readable" on storage.objects;
create policy "Profile avatars are publicly readable"
on storage.objects for select
to public
using (bucket_id = 'cosmic-profile-avatars');

drop policy if exists "Users upload their own profile avatars" on storage.objects;
create policy "Users upload their own profile avatars"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'cosmic-profile-avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Users update their own profile avatars" on storage.objects;
create policy "Users update their own profile avatars"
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

drop policy if exists "Users delete their own profile avatars" on storage.objects;
create policy "Users delete their own profile avatars"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'cosmic-profile-avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
);

-- Enable profile UPDATE events for live avatar refreshes in the app.
do $$
begin
  alter publication supabase_realtime add table public.profiles;
exception
  when duplicate_object then null;
  when undefined_object then
    raise notice 'supabase_realtime publication not found; enable profiles in Database -> Replication.';
end $$;
