-- A hidden profile stays reachable by its UUID, but cannot be enumerated by
-- querying the profiles relation directly with a nickname or an academic filter.
create function private.profile_is_discoverable(target uuid) returns boolean
language sql stable security definer set search_path = ''
return exists (select from public.profile_settings s where s.user_id = target and s.discoverable);

drop policy profiles_visible on public.profiles;
create policy profiles_visible on public.profiles for select to authenticated using (
  (id = (select auth.uid()) and (select private.is_verified()))
  or (private.can_see_person(id) and private.profile_is_discoverable(id))
);

create function public.profile_by_id(target_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', p.id, 'nickname', p.nickname, 'display_name', p.display_name, 'bio', p.bio,
    'avatar_path', p.avatar_path, 'cover_path', p.cover_path, 'career_id', p.career_id,
    'career_name', c.name, 'semester', p.semester
  )
  from public.profiles p join public.careers c on c.id = p.career_id
  where p.id = target_id and private.can_see_person(p.id);
$$;

-- The storage policy must respect the same known-profile access as profile_by_id.
create function private.profile_image_visible(bucket text, path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select case bucket
    when 'avatars' then exists (
      select from public.profiles p where p.avatar_path = path and private.can_see_person(p.id))
    when 'covers' then exists (
      select from public.profiles p where p.cover_path = path and private.can_see_person(p.id))
    else false end;
$$;
create policy profile_image_linked_visible on storage.objects for select to authenticated using (
  bucket_id in ('avatars','covers') and private.profile_image_visible(bucket_id, name)
);

revoke all on function public.profile_by_id(uuid), private.profile_is_discoverable(uuid),
  private.profile_image_visible(text,text) from public, anon, authenticated;
grant execute on function public.profile_by_id(uuid), private.profile_is_discoverable(uuid),
  private.profile_image_visible(text,text) to authenticated;

-- Comments that are visible through a post keep their author's display name,
-- including when that author has opted out of discovery.
create function public.post_comments(target_id uuid, item_limit int default 20)
returns table (body text, created_at timestamptz, display_name text)
language sql stable security definer set search_path = '' as $$
  select c.body, c.created_at, p.display_name
  from public.comments c join public.profiles p on p.id = c.author_id
  where c.post_id = target_id and c.removed_at is null
    and private.can_see_post(target_id) and private.can_see_person(c.author_id)
  order by c.created_at, c.id
  limit greatest(0, least(coalesce(item_limit,20),1000));
$$;
revoke all on function public.post_comments(uuid,int) from public, anon, authenticated;
grant execute on function public.post_comments(uuid,int) to authenticated;
