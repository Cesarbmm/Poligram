-- Serialize all client changes to a pair, including first requests with no existing row.
create function public.change_connection(target_id uuid, action text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  viewer uuid := auth.uid();
  lo uuid := least(viewer, target_id);
  hi uuid := greatest(viewer, target_id);
  relation public.friendships;
begin
  if target_id is null or target_id = viewer or not private.is_member() then
    raise exception 'Perfil no disponible' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(lo::text || '/' || hi::text, 0));
  if action = 'unblock' then
    delete from public.user_blocks where blocker_id = viewer and blocked_id = target_id;
    return;
  end if;
  if action = 'block' then
    if not private.is_active(target_id) then
      raise exception 'Perfil no disponible' using errcode = '42501';
    end if;
    insert into public.user_blocks(blocker_id, blocked_id) values (viewer, target_id) on conflict do nothing;
    delete from public.friendships where user_low = lo and user_high = hi;
    return;
  end if;

  if not private.can_see_person(target_id) then
    raise exception 'Perfil no disponible' using errcode = '42501';
  end if;
  select * into relation from public.friendships where user_low = lo and user_high = hi;
  case action
    when 'request' then
      if relation.status = 'rejected' and relation.requested_by = viewer then
        raise exception 'Solicitud no disponible' using errcode = 'P0002';
      end if;
      insert into public.friendships(user_low, user_high, requested_by) values (lo, hi, viewer)
        on conflict (user_low, user_high) do update
        set status = 'pending', requested_by = viewer, created_at = now(), responded_at = null
        where friendships.status = 'rejected';
    when 'accept' then
      if relation.status = 'accepted' then return; end if;
      update public.friendships set status = 'accepted', responded_at = now()
        where user_low = lo and user_high = hi and status = 'pending' and requested_by = target_id;
      if not found then raise exception 'Solicitud no disponible' using errcode = 'P0002'; end if;
    when 'reject' then
      if relation.status = 'rejected' and relation.requested_by = target_id then return; end if;
      update public.friendships set status = 'rejected', responded_at = now()
        where user_low = lo and user_high = hi and status = 'pending' and requested_by = target_id;
      if not found then raise exception 'Solicitud no disponible' using errcode = 'P0002'; end if;
    when 'cancel' then
      delete from public.friendships
        where user_low = lo and user_high = hi and status = 'pending' and requested_by = viewer;
    when 'remove' then
      delete from public.friendships where user_low = lo and user_high = hi and status = 'accepted';
    else raise exception 'Acción no disponible' using errcode = '22023';
  end case;
end;
$$;

create or replace function public.accept_friendship(requester_id uuid) returns void
language sql security definer set search_path = ''
return public.change_connection(requester_id, 'accept');

create function public.my_connections(section text, page_offset int default 0, page_size int default 20)
returns table (id uuid, nickname text, display_name text)
language sql stable security definer set search_path = '' as $$
  with people as (
    select case when f.user_low = auth.uid() then f.user_high else f.user_low end person_id,
      coalesce(f.responded_at, f.created_at) recency
    from public.friendships f where auth.uid() in (f.user_low, f.user_high)
      and case section when 'friends' then f.status = 'accepted'
        when 'incoming' then f.status = 'pending' and f.requested_by <> auth.uid()
        when 'outgoing' then f.status = 'pending' and f.requested_by = auth.uid()
        else false end
    union all
    select b.blocked_id, b.created_at from public.user_blocks b
      where section = 'blocked' and b.blocker_id = auth.uid()
  )
  select p.id, p.nickname, p.display_name from people items
  join public.profiles p on p.id = items.person_id
  where private.is_member() and (section = 'blocked' or private.can_see_person(p.id))
  order by items.recency desc, p.id
  limit greatest(1, least(coalesce(page_size,20),50)) offset greatest(page_offset,0);
$$;

-- Keep the original Jaccard weights, reasons and exclusions; filter before paging.
create function private.recommend_filtered(unit_filter uuid, career_filter uuid, item_limit int, page_offset int)
returns table (id uuid, nickname text, display_name text, score double precision, reasons text[], career_name text)
language sql stable security definer set search_path = '' as $$
  with network as (
    select user_low person, user_high neighbor from public.friendships where status = 'accepted'
    union all
    select user_high, user_low from public.friendships where status = 'accepted'
  ), neighbors as (
    select person, array_agg(neighbor) items from network
    where private.can_see_person(neighbor) group by person
  ), candidates as (
    select p.id, p.nickname, p.display_name, p.career_id, c.unit_id, c.name career_name,
      array(select ui.interest_id from public.user_interests ui where ui.user_id = p.id) interests,
      coalesce(n.items, array[]::uuid[]) friends,
      array(select m.community_id from public.community_members m
        where m.user_id = p.id and private.can_see_community(m.community_id)) groups
    from public.profiles p join public.careers c on c.id = p.career_id
    join public.profile_settings ps on ps.user_id = p.id
    left join neighbors n on n.person = p.id
    where private.can_see_person(p.id) and (ps.discoverable or p.id = auth.uid())
  ), comparisons as (
    select p.*,
      case when cardinality(v.interests) > 0 then private.jaccard(v.interests, p.interests) end t,
      case when cardinality(v.friends) > 0 then private.jaccard(v.friends, p.friends) end f,
      case when v.career_id = p.career_id then 1.0 when v.unit_id = p.unit_id then 0.5 else 0.0 end a,
      case when cardinality(v.groups) > 0 then private.jaccard(v.groups, p.groups) end g
    from candidates p cross join candidates v
    where v.id = auth.uid() and p.id <> auth.uid()
      and (unit_filter is null or p.unit_id = unit_filter)
      and (career_filter is null or p.career_id = career_filter)
      and not exists (
      select from public.friendships fr
      where fr.user_low = least(auth.uid(), p.id) and fr.user_high = greatest(auth.uid(), p.id)
        and fr.status in ('pending', 'accepted'))
  )
  select c.id, c.nickname, c.display_name,
    (0.4 * coalesce(t, 0) + 0.3 * coalesce(f, 0) + 0.15 * a + 0.15 * coalesce(g, 0)) /
      (0.15 + case when t is null then 0 else 0.4 end + case when f is null then 0 else 0.3 end
        + case when g is null then 0 else 0.15 end) as score,
    array_remove(array[case when t > 0 then 'Intereses en común' end,
      case when f > 0 then 'Amistades en común' end,
      case when a = 1 then 'Misma carrera' when a > 0 then 'Misma unidad académica' end,
      case when g > 0 then 'Comunidades en común' end], null) reasons, c.career_name
  from comparisons c order by score desc, c.nickname, c.id
  limit greatest(1, least(coalesce(item_limit, 20), 50)) offset greatest(page_offset, 0);
$$;

create or replace function public.recommend_people(item_limit int default 20)
returns table (id uuid, nickname text, display_name text, score double precision, reasons text[])
language sql stable security definer set search_path = '' as $$
  select id, nickname, display_name, score, reasons
  from private.recommend_filtered(null, null, item_limit, 0);
$$;

create function public.explore_people(query_text text default '', unit_filter uuid default null,
  career_filter uuid default null, page_size int default 20, page_offset int default 0)
returns table (id uuid, nickname text, display_name text, career_name text, reasons text[])
language plpgsql stable security definer set search_path = '' as $$
declare query text := left(ltrim(lower(btrim(coalesce(query_text,''))), '@'), 80);
begin
  if not private.is_member() then return; end if;
  if query = '' then
    return query select r.id, r.nickname, r.display_name, r.career_name, r.reasons
      from private.recommend_filtered(unit_filter, career_filter, page_size, page_offset) r;
  end if;
  return query
    select p.id, p.nickname, p.display_name, c.name, array[]::text[]
    from public.profiles p
    join public.profile_settings s on s.user_id = p.id and s.discoverable
    join public.careers c on c.id = p.career_id
    where p.id <> auth.uid() and private.can_see_person(p.id)
      and (unit_filter is null or c.unit_id = unit_filter)
      and (career_filter is null or c.id = career_filter)
      and (p.nickname like replace(replace(replace(query, '!', '!!'), '%', '!%'), '_', '!_') || '%' escape '!'
        or starts_with(lower(p.display_name), query))
    order by (p.nickname = query) desc, p.nickname, p.id
    limit greatest(1, least(coalesce(page_size,20),50)) offset greatest(page_offset,0);
end;
$$;

create function public.connection_state(target_id uuid) returns text
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select case
      when f.status = 'accepted' then 'friends'
      when f.status = 'pending' and f.requested_by = auth.uid() then 'outgoing'
      when f.status = 'pending' then 'incoming'
      when f.status = 'rejected' and f.requested_by = auth.uid() then 'declined'
      else 'none' end
    from public.friendships f
    where private.can_see_person(target_id)
      and f.user_low = least(auth.uid(), target_id) and f.user_high = greatest(auth.uid(), target_id)
  ), 'none');
$$;

revoke all on function private.recommend_filtered(uuid,uuid,int,int) from public, anon, authenticated;
revoke all on function public.change_connection(uuid,text), public.my_connections(text,int,int),
  public.explore_people(text,uuid,uuid,int,int), public.connection_state(uuid)
  from public, anon, authenticated;
grant execute on function public.change_connection(uuid,text), public.my_connections(text,int,int),
  public.explore_people(text,uuid,uuid,int,int), public.connection_state(uuid) to authenticated;
