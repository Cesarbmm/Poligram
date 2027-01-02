create index if not exists communities_kind_name
  on public.communities (kind, name);

create function private.slugify_community(name_value text) returns text
language sql immutable set search_path = '' as $$
  select pg_catalog.btrim(
    pg_catalog.regexp_replace(
      pg_catalog.lower(
        pg_catalog.translate(
          coalesce(name_value, ''),
          'áàäâãéèëêíìïîóòöôõúùüûñçÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇ',
          'aaaaaeeeeiiiiooooouuuuncaaaaaeeeeiiiiooooouuuunc'
        )
      ),
      '[^a-z0-9]+',
      '-',
      'g'
    ),
    '-'
  );
$$;

create function public.list_communities(
  kind_value text default null,
  query_text text default '',
  only_mine boolean default false,
  page_size int default 20,
  page_offset int default 0
)
returns table (
  id uuid,
  slug text,
  name text,
  description text,
  kind public.community_kind,
  visibility public.community_visibility,
  viewer_role public.community_role,
  member_count integer,
  upcoming_events_count integer,
  active_listings_count integer
)
language plpgsql stable security definer set search_path = '' as $$
declare
  target_kind public.community_kind;
  raw_kind text := pg_catalog.btrim(coalesce(kind_value, ''));
  query text := pg_catalog.left(pg_catalog.lower(pg_catalog.btrim(coalesce(query_text, ''))), 80);
  escaped text := pg_catalog.replace(
    pg_catalog.replace(
      pg_catalog.replace(query, '!', '!!'),
      '%',
      '!%'
    ),
    '_',
    '!_'
  );
begin
  if not private.is_member() then return; end if;
  if raw_kind <> '' then
    if raw_kind not in ('marketplace', 'sports', 'academic', 'culture', 'reading') then
      raise exception 'Tipo de comunidad inválido' using errcode = '22023';
    end if;
    target_kind := raw_kind::public.community_kind;
  end if;

  return query
    select
      c.id,
      c.slug,
      c.name,
      c.description,
      c.kind,
      c.visibility,
      mine.role as viewer_role,
      (
        select count(*)::integer
        from public.community_members m
        where m.community_id = c.id and private.is_active(m.user_id)
      ) as member_count,
      (
        select count(*)::integer
        from public.events e
        where e.community_id = c.id
          and e.status = 'scheduled'
          and e.ends_at > statement_timestamp()
          and private.can_see_person(e.organizer_id)
      ) as upcoming_events_count,
      (
        select count(*)::integer
        from public.marketplace_listings l
        where l.community_id = c.id
          and l.status in ('available', 'reserved')
          and private.can_see_person(l.seller_id)
      ) as active_listings_count
    from public.communities c
    left join public.community_members mine
      on mine.community_id = c.id and mine.user_id = auth.uid()
    where private.can_see_community(c.id)
      and (target_kind is null or c.kind = target_kind)
      and (not coalesce(only_mine, false) or mine.role is not null)
      and (
        query = ''
        or pg_catalog.lower(c.name) like '%' || escaped || '%' escape '!'
        or pg_catalog.lower(c.description) like '%' || escaped || '%' escape '!'
      )
    order by c.name asc, c.id asc
    limit greatest(1, least(coalesce(page_size, 20), 50))
    offset greatest(coalesce(page_offset, 0), 0);
end;
$$;

create function public.community_details(target_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', c.id,
    'slug', c.slug,
    'name', c.name,
    'description', c.description,
    'kind', c.kind,
    'visibility', c.visibility,
    'created_at', c.created_at,
    'owner_id', case when private.can_see_person(c.owner_id) then c.owner_id else null end,
    'owner_name', (
      select p.display_name
      from public.profiles p
      where p.id = c.owner_id and private.can_see_person(p.id)
    ),
    'viewer_role', (
      select m.role
      from public.community_members m
      where m.community_id = c.id and m.user_id = auth.uid()
    ),
    'member_count', (
      select count(*)::integer
      from public.community_members m
      where m.community_id = c.id and private.is_active(m.user_id)
    ),
    'upcoming_events_count', (
      select count(*)::integer
      from public.events e
      where e.community_id = c.id
        and e.status = 'scheduled'
        and e.ends_at > statement_timestamp()
        and private.can_see_person(e.organizer_id)
    ),
    'active_listings_count', (
      select count(*)::integer
      from public.marketplace_listings l
      where l.community_id = c.id
        and l.status in ('available', 'reserved')
        and private.can_see_person(l.seller_id)
    )
  )
  from public.communities c
  where c.id = target_id
    and private.is_member()
    and private.can_see_community(c.id);
$$;

create function public.community_members_page(
  target_id uuid,
  page_size int default 20,
  page_offset int default 0
)
returns table (
  user_id uuid,
  display_name text,
  nickname text,
  avatar_path text,
  role public.community_role,
  joined_at timestamptz
)
language sql stable security definer set search_path = '' as $$
  select p.id, p.display_name, p.nickname, p.avatar_path, m.role, m.joined_at
  from public.community_members m
  join public.profiles p on p.id = m.user_id
  where m.community_id = target_id
    and private.is_member()
    and private.can_see_community(target_id)
    and private.can_see_person(m.user_id)
  order by
    case m.role when 'owner' then 0 when 'moderator' then 1 else 2 end asc,
    m.joined_at asc,
    p.id asc
  limit greatest(1, least(coalesce(page_size, 20), 50))
  offset greatest(coalesce(page_offset, 0), 0);
$$;

create function public.create_community(
  name_value text,
  description_value text default '',
  kind_value text default 'academic',
  visibility_value text default 'institution'
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  target uuid;
  name_text text := pg_catalog.regexp_replace(name_value, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  description_text text := pg_catalog.regexp_replace(coalesce(description_value, ''), '^[[:space:]]+|[[:space:]]+$', '', 'g');
  kind_text text := pg_catalog.btrim(coalesce(kind_value, ''));
  visibility_text text := pg_catalog.btrim(coalesce(visibility_value, ''));
  slug_base text;
  slug_value text;
begin
  if not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  if name_text is null or char_length(name_text) not between 3 and 80 then
    raise exception 'Escribe un nombre de entre 3 y 80 caracteres' using errcode = '22023';
  end if;
  if char_length(description_text) > 500 then
    raise exception 'La descripción no puede superar 500 caracteres' using errcode = '22023';
  end if;
  if kind_text not in ('marketplace', 'sports', 'academic', 'culture', 'reading') then
    raise exception 'Tipo de comunidad inválido' using errcode = '22023';
  end if;
  if visibility_text not in ('institution', 'members') then
    raise exception 'Visibilidad inválida' using errcode = '22023';
  end if;

  slug_base := pg_catalog.btrim(pg_catalog.left(private.slugify_community(name_text), 48), '-');
  if char_length(slug_base) < 2 then
    raise exception 'El nombre debe incluir letras o números' using errcode = '22023';
  end if;
  slug_value := slug_base || '-' || pg_catalog.substr(pg_catalog.replace(gen_random_uuid()::text, '-', ''), 1, 8);

  insert into public.communities (owner_id, slug, name, description, kind, visibility)
  values (
    auth.uid(),
    slug_value,
    name_text,
    description_text,
    kind_text::public.community_kind,
    visibility_text::public.community_visibility
  )
  returning id into target;

  insert into public.community_members (community_id, user_id, role)
  values (target, auth.uid(), 'owner');

  return target;
end;
$$;

create function public.update_community(
  target_id uuid,
  name_value text,
  description_value text,
  visibility_value text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  name_text text := pg_catalog.regexp_replace(name_value, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  description_text text := pg_catalog.regexp_replace(coalesce(description_value, ''), '^[[:space:]]+|[[:space:]]+$', '', 'g');
  visibility_text text := pg_catalog.btrim(coalesce(visibility_value, ''));
begin
  if target_id is null or not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;

  perform from public.communities where id = target_id for update;
  if not found or not exists (
    select from public.community_members m
    where m.community_id = target_id
      and m.user_id = auth.uid()
      and m.role = 'owner'
  ) then
    raise exception 'Solo quien administra la comunidad puede editarla' using errcode = '42501';
  end if;

  if name_text is null or char_length(name_text) not between 3 and 80 then
    raise exception 'Escribe un nombre de entre 3 y 80 caracteres' using errcode = '22023';
  end if;
  if char_length(description_text) > 500 then
    raise exception 'La descripción no puede superar 500 caracteres' using errcode = '22023';
  end if;
  if visibility_text not in ('institution', 'members') then
    raise exception 'Visibilidad inválida' using errcode = '22023';
  end if;
  if char_length(private.slugify_community(name_text)) < 2 then
    raise exception 'El nombre debe incluir letras o números' using errcode = '22023';
  end if;

  update public.communities
  set name = name_text,
      description = description_text,
      visibility = visibility_text::public.community_visibility
  where id = target_id;
end;
$$;

create function public.join_community(community_value uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  target public.communities;
begin
  if community_value is null or not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;

  select * into target from public.communities where id = community_value for update;
  if not found then
    raise exception 'Comunidad no disponible' using errcode = '42501';
  end if;

  if exists (
    select from public.community_members m
    where m.community_id = community_value and m.user_id = auth.uid()
  ) then
    return;
  end if;

  if target.visibility <> 'institution' then
    raise exception 'Esta comunidad es privada' using errcode = '42501';
  end if;

  insert into public.community_members (community_id, user_id, role)
  values (community_value, auth.uid(), 'member')
  on conflict do nothing;
end;
$$;

create function public.leave_community(community_value uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_member_role public.community_role;
begin
  if community_value is null or not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;

  perform from public.communities where id = community_value for update;
  select m.role into v_member_role
  from public.community_members m
  where m.community_id = community_value and m.user_id = auth.uid();

  if not found then return; end if;
  if v_member_role = 'owner' then
    raise exception 'Transfiere la administración antes de salir' using errcode = '22023';
  end if;

  delete from public.community_members
  where community_id = community_value and user_id = auth.uid();
end;
$$;

create function public.change_member_role(
  community_value uuid,
  member_value uuid,
  role_value text
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  next_role text := pg_catalog.btrim(coalesce(role_value, ''));
begin
  if community_value is null or member_value is null or not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  if next_role not in ('owner', 'moderator', 'member') then
    raise exception 'Rol inválido' using errcode = '22023';
  end if;

  perform from public.communities where id = community_value for update;
  if not found or not exists (
    select from public.community_members m
    where m.community_id = community_value
      and m.user_id = auth.uid()
      and m.role = 'owner'
  ) then
    raise exception 'Solo quien administra la comunidad puede cambiar roles' using errcode = '42501';
  end if;

  if member_value = auth.uid() then
    if next_role = 'owner' then return; end if;
    raise exception 'Transfiere la administración antes de cambiar tu rol' using errcode = '22023';
  end if;

  if not private.can_see_person(member_value) or not exists (
    select from public.community_members m
    where m.community_id = community_value and m.user_id = member_value
  ) then
    raise exception 'Miembro no disponible' using errcode = 'P0002';
  end if;

  if next_role = 'owner' then
    update public.community_members
    set role = 'moderator'
    where community_id = community_value
      and user_id = auth.uid()
      and role = 'owner';

    update public.community_members
    set role = 'owner'
    where community_id = community_value
      and user_id = member_value;

    update public.communities
    set owner_id = member_value
    where id = community_value;
  else
    update public.community_members
    set role = next_role::public.community_role
    where community_id = community_value
      and user_id = member_value;
  end if;
end;
$$;

revoke all on function
  private.slugify_community(text),
  public.list_communities(text, text, boolean, int, int),
  public.community_details(uuid),
  public.community_members_page(uuid, int, int),
  public.create_community(text, text, text, text),
  public.update_community(uuid, text, text, text),
  public.join_community(uuid),
  public.leave_community(uuid),
  public.change_member_role(uuid, uuid, text)
from public, anon, authenticated;

grant execute on function
  public.list_communities(text, text, boolean, int, int),
  public.community_details(uuid),
  public.community_members_page(uuid, int, int),
  public.create_community(text, text, text, text),
  public.update_community(uuid, text, text, text),
  public.join_community(uuid),
  public.leave_community(uuid),
  public.change_member_role(uuid, uuid, text)
to authenticated;