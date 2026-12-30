alter table public.profiles add column bio text not null default ''
  check (char_length(bio) <= 300);

-- The gallery selector uses both private buckets with the same path contract.
drop policy avatar_upload_self on storage.objects;
drop policy avatar_delete_unlinked on storage.objects;

create function private.unlinked_profile_image(bucket text, path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_member() and not exists (
    select from public.profiles p
    where p.id = auth.uid() and
      case bucket when 'avatars' then p.avatar_path = path
                  when 'covers' then p.cover_path = path else false end
  );
$$;
revoke all on function private.unlinked_profile_image(text,text) from public, anon, authenticated;
grant execute on function private.unlinked_profile_image(text,text) to authenticated;

create policy profile_image_upload on storage.objects for insert to authenticated with check (
  bucket_id in ('avatars','covers') and (select private.is_member())
  and name ~ ('^' || (select auth.uid())::text || '/[0-9a-f-]{36}\.(jpg|png|webp)$')
);
create policy profile_image_pending_read on storage.objects for select to authenticated using (
  bucket_id in ('avatars','covers') and owner_id = (select auth.uid())::text
  and private.unlinked_profile_image(bucket_id, name)
);
create policy profile_image_pending_delete on storage.objects for delete to authenticated using (
  bucket_id in ('avatars','covers') and owner_id = (select auth.uid())::text
  and private.unlinked_profile_image(bucket_id, name)
);

create function private.validate_profile_image(bucket text, path text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if path is null then return; end if;
  perform from storage.objects o
    where o.bucket_id = bucket and o.name = path
      and o.owner_id = auth.uid()::text
      and o.name ~ ('^' || auth.uid()::text || '/[0-9a-f-]{36}\.(jpg|png|webp)$')
      and (o.metadata->>'size')::integer between 1 and 5242880
      and o.metadata->>'mimetype' = case split_part(path, '.', 2)
        when 'jpg' then 'image/jpeg' when 'png' then 'image/png' when 'webp' then 'image/webp' end
    for update;
  if not found then raise exception 'Imagen no disponible' using errcode = '42501'; end if;
end;
$$;
revoke all on function private.validate_profile_image(text,text) from public, anon, authenticated;

create function public.update_my_profile(draft jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  previous public.profiles;
  next_name text;
  next_nickname text;
  next_bio text;
  next_avatar text;
  next_cover text;
begin
  if not private.is_member() then raise exception 'Acceso no autorizado' using errcode = '42501'; end if;
  if jsonb_typeof(draft) is distinct from 'object' or draft -
    array['display_name','nickname','bio','discoverable','avatar_path','cover_path'] <> '{}'::jsonb
    or (draft ? 'discoverable' and jsonb_typeof(draft->'discoverable') <> 'boolean')
    or (draft ? 'display_name' and jsonb_typeof(draft->'display_name') <> 'string')
    or (draft ? 'nickname' and jsonb_typeof(draft->'nickname') <> 'string')
    or (draft ? 'bio' and jsonb_typeof(draft->'bio') <> 'string') then
    raise exception 'Datos de perfil inválidos' using errcode = '23514';
  end if;
  select * into strict previous from public.profiles where id = auth.uid() for update;
  next_name := coalesce(btrim(draft->>'display_name'), previous.display_name);
  next_nickname := coalesce(lower(btrim(draft->>'nickname')), previous.nickname);
  next_bio := coalesce(btrim(draft->>'bio'), previous.bio);
  next_avatar := case when draft ? 'avatar_path' then draft->>'avatar_path' else previous.avatar_path end;
  next_cover := case when draft ? 'cover_path' then draft->>'cover_path' else previous.cover_path end;

  if next_avatar is distinct from previous.avatar_path then
    perform private.validate_profile_image('avatars', next_avatar);
  end if;
  if next_cover is distinct from previous.cover_path then
    perform private.validate_profile_image('covers', next_cover);
  end if;
  update public.profiles set display_name = next_name, nickname = next_nickname, bio = next_bio,
    avatar_path = next_avatar, cover_path = next_cover where id = auth.uid();
  if draft ? 'discoverable' then
    update public.profile_settings set discoverable = (draft->>'discoverable')::boolean
    where user_id = auth.uid();
  end if;
  return jsonb_build_object(
    'old_avatar', case when previous.avatar_path is distinct from next_avatar then previous.avatar_path end,
    'old_cover', case when previous.cover_path is distinct from next_cover then previous.cover_path end
  );
end;
$$;

create or replace function public.link_avatar(path_value text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if path_value is null then raise exception 'Foto no disponible' using errcode = '42501'; end if;
  perform public.update_my_profile(jsonb_build_object('avatar_path', path_value));
end;
$$;

create index posts_profile_page on public.posts (author_id, published_at desc, id)
  where removed_at is null;

-- Invoker rights preserve the audience of every post, event and media row.
create function public.profile_content(target_id uuid, section text, page_offset int default 0,
  page_size int default 20)
returns table (id uuid, body text, published_at timestamptz, photo_path text, event_id uuid,
  event_title text, event_start timestamptz, event_end timestamptz)
language sql stable set search_path = '' as $$
  select p.id, p.body, p.published_at, m.object_path, e.id, e.title, e.starts_at, e.ends_at
  from public.posts p
  left join public.events e on e.id = p.event_id
  left join lateral (
    select pm.object_path from public.post_media pm where pm.post_id = p.id order by pm.id limit 1
  ) m on true
  where p.author_id = target_id and p.removed_at is null and p.published_at <= statement_timestamp()
    and case section
      when 'posts' then p.event_id is null
      when 'photos' then m.object_path is not null
      when 'activity' then e.status = 'scheduled' and e.ends_at > statement_timestamp()
      when 'history' then p.author_id = auth.uid() and
        (e.status in ('completed','cancelled') or e.ends_at <= statement_timestamp())
      else false end
  order by case when section = 'activity' then e.starts_at end,
    p.published_at desc, p.id
  limit greatest(1, least(coalesce(page_size,20),50)) offset greatest(page_offset,0);
$$;

revoke all on function public.update_my_profile(jsonb), public.profile_content(uuid,text,int,int)
  from public, anon, authenticated;
grant execute on function public.update_my_profile(jsonb), public.profile_content(uuid,text,int,int)
  to authenticated;
