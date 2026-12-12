alter table public.events add unique (id, community_id);
alter table public.posts add foreign key (event_id, community_id) references public.events(id, community_id);
alter table public.posts add check (event_id is null or community_id is not null);

create function private.jaccard(left_ids uuid[], right_ids uuid[]) returns double precision
language sql immutable set search_path = '' as $$
  with shared as (select count(*) n from unnest(left_ids) id where id = any(right_ids))
  select n::double precision / greatest(cardinality(left_ids) + cardinality(right_ids) - n, 1) from shared;
$$;
revoke execute on function private.jaccard(uuid[],uuid[]) from public, anon, authenticated;

create function public.save_onboarding_identity(name_value text, nickname_value text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_verified() then raise exception 'Acceso no autorizado' using errcode = '42501'; end if;
  if name_value is null or nickname_value is null then raise exception 'Identidad incompleta' using errcode = '23514'; end if;
  update public.profiles set display_name = btrim(name_value), nickname = lower(btrim(nickname_value))
    where id = auth.uid();
end;
$$;

create function public.save_onboarding_academics(career_value uuid, semester_value integer) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_verified() then raise exception 'Acceso no autorizado' using errcode = '42501'; end if;
  if career_value is null or semester_value is null then raise exception 'Datos académicos incompletos' using errcode = '23514'; end if;
  update public.profiles set career_id = career_value, semester = semester_value where id = auth.uid();
end;
$$;

create function public.save_interests(interest_ids uuid[], complete_onboarding boolean default false) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_verified() then raise exception 'Acceso no autorizado' using errcode = '42501'; end if;
  perform from public.profiles where id = auth.uid() for update;
  delete from public.user_interests where user_id = auth.uid();
  insert into public.user_interests(user_id, interest_id)
    select auth.uid(), id from unnest(coalesce(interest_ids, array[]::uuid[])) as item(id)
    on conflict do nothing;
  if complete_onboarding then
    update public.profiles set onboarding_completed_at = coalesce(onboarding_completed_at, now())
      where id = auth.uid();
  end if;
end;
$$;

create function public.link_avatar(path_value text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_member() or not exists (
    select from storage.objects o where o.bucket_id = 'avatars' and o.name = path_value
      and o.owner_id = auth.uid()::text and (storage.foldername(o.name))[1] = auth.uid()::text
  ) then raise exception 'Foto no disponible' using errcode = '42501'; end if;
  update public.profiles set avatar_path = path_value where id = auth.uid();
end;
$$;

create function public.accept_friendship(requester_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if requester_id = auth.uid() or not private.can_see_person(requester_id) then
    raise exception 'Solicitud no disponible' using errcode = '42501';
  end if;
  update public.friendships set status = 'accepted', responded_at = now()
    where user_low = least(auth.uid(), requester_id) and user_high = greatest(auth.uid(), requester_id)
      and status = 'pending' and requested_by = requester_id;
  if not found and not private.is_friend(requester_id) then
    raise exception 'Solicitud no disponible' using errcode = 'P0002';
  end if;
end;
$$;

create function public.reserve_event(target_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare target public.events;
begin
  if not private.can_see_event(target_id) then raise exception 'Evento no disponible' using errcode = '42501'; end if;
  select * into target from public.events where id = target_id for update;
  if not found or target.status <> 'scheduled' or target.starts_at <= statement_timestamp() then
    raise exception 'Evento cerrado' using errcode = '22023';
  end if;
  if exists (select from public.event_participants where event_id = target_id and user_id = auth.uid()) then return; end if;
  if target.capacity is not null and
    (select count(*) from public.event_participants where event_id = target_id) >= target.capacity then
    raise exception 'No quedan cupos' using errcode = '22023';
  end if;
  insert into public.event_participants (event_id, user_id) values (target_id, auth.uid());
end;
$$;

create function public.ranked_feed(item_limit int default 20)
returns table (id uuid, author_id uuid, author_name text, body text, published_at timestamptz,
  event_id uuid, photo_path text, score double precision)
language sql stable security definer set search_path = '' as $$
  with viewer as (
    select p.career_id, c.unit_id,
      array(select ui.interest_id from public.user_interests ui where ui.user_id = p.id) interests
    from public.profiles p join public.careers c on c.id = p.career_id
    where p.id = auth.uid() and private.is_member()
  ), signals as (
    select p.id, p.author_id, author.display_name, p.body, p.published_at, p.event_id,
      (select pm.object_path from public.post_media pm where pm.post_id = p.id order by pm.id limit 1) photo_path,
      case when cardinality(v.interests) > 0 then (
        select count(*) filter (where pt.interest_id = any(v.interests))::double precision /
          greatest(cardinality(v.interests) + count(*) -
            count(*) filter (where pt.interest_id = any(v.interests)), 1)
        from public.post_tags pt where pt.post_id = p.id
      ) end topic,
      power(0.5::double precision,
        greatest(extract(epoch from (statement_timestamp() - p.published_at)), 0)::double precision / 604800) recency,
      greatest(case when private.is_friend(author.id) then 1 else 0 end,
        case when v.career_id = author.career_id then 0.75 when v.unit_id = c.unit_id then 0.5 else 0 end)::double precision proximity
    from viewer v cross join public.posts p join public.profiles author on author.id = p.author_id
    join public.careers c on c.id = author.career_id left join public.events e on e.id = p.event_id
    where private.can_see_post(p.id) and p.published_at <= statement_timestamp()
      and (p.event_id is null or (e.ends_at > statement_timestamp() and e.status = 'scheduled'))
  )
  select s.id, s.author_id, s.display_name, s.body, s.published_at, s.event_id, s.photo_path,
    (0.5 * coalesce(s.topic, 0) + 0.3 * s.recency + 0.2 * s.proximity)
      / (case when s.topic is null then 0.5 else 1 end) as score
  from signals s order by score desc, s.published_at desc, s.id
  limit greatest(1, least(coalesce(item_limit, 20), 50));
$$;

create function public.recommend_people(item_limit int default 20)
returns table (id uuid, nickname text, display_name text, score double precision, reasons text[])
language sql stable security definer set search_path = '' as $$
  with network as (
    select user_low person, user_high neighbor from public.friendships where status = 'accepted'
    union all
    select user_high, user_low from public.friendships where status = 'accepted'
  ), neighbors as (
    select person, array_agg(neighbor) items from network
    where private.can_see_person(neighbor) group by person
  ), candidates as (
    select p.id, p.nickname, p.display_name, p.career_id, c.unit_id,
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
    where v.id = auth.uid() and p.id <> auth.uid() and not exists (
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
      case when g > 0 then 'Comunidades en común' end], null) reasons
  from comparisons c order by score desc, c.nickname, c.id
  limit greatest(1, least(coalesce(item_limit, 20), 50));
$$;

revoke all on function public.save_onboarding_identity(text,text), public.save_onboarding_academics(uuid,integer),
  public.save_interests(uuid[],boolean), public.link_avatar(text), public.accept_friendship(uuid),
  public.reserve_event(uuid), public.ranked_feed(int), public.recommend_people(int) from public, anon, authenticated;
grant execute on function public.save_onboarding_identity(text,text), public.save_onboarding_academics(uuid,integer),
  public.save_interests(uuid[],boolean), public.link_avatar(text), public.accept_friendship(uuid),
  public.reserve_event(uuid), public.ranked_feed(int), public.recommend_people(int) to authenticated;
