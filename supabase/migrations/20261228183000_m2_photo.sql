create function private.unlinked_photo(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_member() and not exists(select from public.post_media where object_path=path);
$$;
revoke all on function private.unlinked_photo(text) from public,anon;
grant execute on function private.unlinked_photo(text) to authenticated;

create policy post_upload on storage.objects for insert to authenticated with check (
  bucket_id='post-media' and (select private.is_member())
  and name ~ ('^[0-9a-f-]{36}/' || (select auth.uid())::text || '\.(jpg|png|webp)$')
);
create policy post_pending_read on storage.objects for select to authenticated using (
  bucket_id='post-media' and owner_id=(select auth.uid())::text and private.unlinked_photo(name)
);
create policy post_pending_delete on storage.objects for delete to authenticated using (
  bucket_id='post-media' and owner_id=(select auth.uid())::text and private.unlinked_photo(name)
);

create function private.link_photo(target uuid,path text) returns void
language plpgsql set search_path = '' as $$
begin
  insert into public.post_media(post_id,object_path,mime_type,bytes)
    select target,name,metadata->>'mimetype',(metadata->>'size')::int from storage.objects
    where name=path and bucket_id='post-media' and owner_id=auth.uid()::text
      and name ~ ('^'||target::text||'/'||auth.uid()::text||'\.(jpg|png|webp)$')
    for update;
  if not found then raise exception 'Foto no disponible'; end if;
end $$;
revoke all on function private.link_photo(uuid,text) from public,anon,authenticated;

create or replace function public.publish_post(draft jsonb) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  target uuid := coalesce(split_part(draft->>'photo','/',1)::uuid,gen_random_uuid());
begin
  perform private.write_post(target, draft);
  if draft->>'photo' is not null then perform private.link_photo(target,draft->>'photo'); end if;
  return target;
end $$;
revoke all on function public.publish_post(jsonb) from public, anon;
grant execute on function public.publish_post(jsonb) to authenticated;
