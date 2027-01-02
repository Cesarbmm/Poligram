-- Bloque B (M4): gestión completa de eventos, cupos, media privada (event-media),
-- privacidad M3 en event_details, asistentes visibles y Mis planes.

-- 1) Helpers de permisos y media privada para eventos.
create function private.can_manage_event(target uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.can_see_event(target) and exists (
    select from public.events e
    where e.id = target
      and (
        e.organizer_id = auth.uid()
        or exists (
          select from public.community_members m
          where m.community_id = e.community_id
            and m.user_id = auth.uid()
            and m.role in ('owner', 'moderator')
        )
      )
  );
$$;

create function private.unlinked_event_media(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_member()
    and not exists (select from public.event_media m where m.object_path = path);
$$;

create function private.can_upload_event_media(path text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  target uuid;
begin
  if not private.is_member() then
    return false;
  end if;
  if path is null or path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$' then
    return false;
  end if;
  target := pg_catalog.split_part(path, '/', 1)::uuid;
  if exists (select from public.events e where e.id = target) then
    return private.can_manage_event(target);
  end if;
  return true;
end;
$$;

create function private.link_event_photo(target uuid, path text) returns void
language plpgsql set search_path = '' as $$
declare
  mime_value text;
  size_value integer;
begin
  if path is null or path !~ ('^' || target::text || '/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$') then
    raise exception 'Imagen inválida' using errcode = '22023';
  end if;
  select o.metadata->>'mimetype', (o.metadata->>'size')::int
    into mime_value, size_value
  from storage.objects o
  where o.name = path
    and o.bucket_id = 'event-media'
    and o.owner_id = auth.uid()::text
  for update;
  if not found then
    raise exception 'Imagen no disponible' using errcode = '42501';
  end if;
  if mime_value is null
     or mime_value not in ('image/jpeg', 'image/png', 'image/webp')
     or size_value is null
     or size_value not between 1 and 5242880 then
    raise exception 'Formato o tamaño de imagen inválido' using errcode = '22023';
  end if;
  delete from public.event_media where event_id = target;
  insert into public.event_media (event_id, object_path, mime_type, bytes)
  values (target, path, mime_value, size_value);
end;
$$;

revoke all on function private.can_manage_event(uuid),
  private.unlinked_event_media(text),
  private.can_upload_event_media(text),
  private.link_event_photo(uuid, text)
from public, anon, authenticated;

grant execute on function private.can_manage_event(uuid),
  private.unlinked_event_media(text),
  private.can_upload_event_media(text)
to authenticated;

-- 2) Políticas de carga y limpieza de objetos pendientes en event-media.
-- (La lectura de objetos enlazados ya la cubre media_read -> event_media_visible.)
create policy event_media_upload on storage.objects for insert to authenticated with check (
  bucket_id = 'event-media' and private.can_upload_event_media(name)
);
create policy event_media_pending_read on storage.objects for select to authenticated using (
  bucket_id = 'event-media'
  and owner_id = (select auth.uid())::text
  and private.unlinked_event_media(name)
);
create policy event_media_pending_delete on storage.objects for delete to authenticated using (
  bucket_id = 'event-media'
  and owner_id = (select auth.uid())::text
  and private.unlinked_event_media(name)
);

-- 3) Publicar evento con cupo y portada opcional (reemplaza la firma de 6 args).
drop function if exists public.publish_community_event(
  uuid, text, text, text, timestamptz, timestamptz
);

create function public.publish_community_event(
  community_value uuid,
  title_value text,
  description_value text,
  location_value text,
  starts_value timestamptz,
  ends_value timestamptz,
  capacity_value integer default null,
  photo_path_value text default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  target uuid;
  scope public.audience;
  title_text text := regexp_replace(title_value, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  description_text text := regexp_replace(description_value, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  location_text text := regexp_replace(location_value, '^[[:space:]]+|[[:space:]]+$', '', 'g');
begin
  if not private.is_member() then
    raise exception 'Acceso denegado' using errcode = '42501';
  end if;
  select case
    when c.visibility = 'institution' then 'institution'::public.audience
    else 'community'::public.audience
  end
    into scope
  from public.communities c
  join public.community_members m on m.community_id = c.id
  where c.id = community_value and m.user_id = auth.uid();
  if not found then
    raise exception 'Selecciona una comunidad a la que pertenezcas' using errcode = '42501';
  end if;
  if title_text is null or char_length(title_text) not between 1 and 120
     or description_text is null or char_length(description_text) not between 1 and 5000
     or location_text is null or char_length(location_text) not between 1 and 200
     or starts_value is null or ends_value is null
     or starts_value <= statement_timestamp()
     or ends_value <= starts_value
     or not isfinite(starts_value) or not isfinite(ends_value) then
    raise exception 'Datos del evento inválidos' using errcode = '22023';
  end if;
  if capacity_value is not null and capacity_value not between 1 and 10000 then
    raise exception 'El cupo debe estar entre 1 y 10000' using errcode = '22023';
  end if;
  if photo_path_value is not null then
    if photo_path_value !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$' then
      raise exception 'Imagen inválida' using errcode = '22023';
    end if;
    target := pg_catalog.split_part(photo_path_value, '/', 1)::uuid;
  else
    target := gen_random_uuid();
  end if;

  insert into public.events (
    id, community_id, organizer_id, title, description, location, starts_at, ends_at, capacity
  )
  values (
    target, community_value, auth.uid(), title_text, description_text, location_text,
    starts_value, ends_value, capacity_value
  );

  insert into public.posts (author_id, community_id, event_id, audience, body)
  values (auth.uid(), community_value, target, scope, description_text);

  if photo_path_value is not null then
    perform private.link_event_photo(target, photo_path_value);
  end if;

  return target;
end;
$$;

-- 4) Editar evento (solo organizador o owner/moderator de la comunidad, solo si scheduled).
create function public.update_event(
  target_id uuid,
  title_value text,
  description_value text,
  location_value text,
  starts_value timestamptz,
  ends_value timestamptz,
  capacity_value integer default null,
  photo_path_value text default null,
  clear_photo boolean default false
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  target public.events;
  current_count integer;
  title_text text := regexp_replace(title_value, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  description_text text := regexp_replace(description_value, '^[[:space:]]+|[[:space:]]+$', '', 'g');
  location_text text := regexp_replace(location_value, '^[[:space:]]+|[[:space:]]+$', '', 'g');
begin
  if not private.can_manage_event(target_id) then
    raise exception 'No tienes permisos para editar este evento' using errcode = '42501';
  end if;
  select * into target from public.events where id = target_id for update;
  if not found or target.status <> 'scheduled' then
    raise exception 'Solo puedes editar eventos programados' using errcode = '22023';
  end if;
  if title_text is null or char_length(title_text) not between 1 and 120
     or description_text is null or char_length(description_text) not between 1 and 5000
     or location_text is null or char_length(location_text) not between 1 and 200
     or starts_value is null or ends_value is null
     or ends_value <= starts_value
     or not isfinite(starts_value) or not isfinite(ends_value) then
    raise exception 'Datos del evento inválidos' using errcode = '22023';
  end if;
  if starts_value is distinct from target.starts_at and starts_value <= statement_timestamp() then
    raise exception 'La fecha de inicio debe ser futura' using errcode = '22023';
  end if;
  if capacity_value is not null and capacity_value not between 1 and 10000 then
    raise exception 'El cupo debe estar entre 1 y 10000' using errcode = '22023';
  end if;
  select count(*)::int into current_count
  from public.event_participants where event_id = target_id;
  if capacity_value is not null and capacity_value < current_count then
    raise exception 'El cupo no puede ser menor a los asistentes confirmados' using errcode = '22023';
  end if;

  update public.events
  set title = title_text,
      description = description_text,
      location = location_text,
      starts_at = starts_value,
      ends_at = ends_value,
      capacity = capacity_value
  where id = target_id;

  update public.posts
  set body = description_text
  where event_id = target_id and removed_at is null;

  if photo_path_value is not null then
    perform private.link_event_photo(target_id, photo_path_value);
  elsif coalesce(clear_photo, false) then
    delete from public.event_media where event_id = target_id;
  end if;
end;
$$;

-- 5) Cambiar estado: scheduled -> cancelled | completed (solo tras iniciar).
create function public.set_event_status(
  target_id uuid,
  status_value public.event_status
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  target public.events;
begin
  if not private.can_manage_event(target_id) then
    raise exception 'No tienes permisos para actualizar este evento' using errcode = '42501';
  end if;
  if status_value is null then
    raise exception 'Estado inválido' using errcode = '22023';
  end if;
  select * into target from public.events where id = target_id for update;
  if not found then
    raise exception 'Evento no disponible' using errcode = '42501';
  end if;
  if target.status = status_value then
    return;
  end if;
  if target.status <> 'scheduled' then
    raise exception 'El estado del evento ya no se puede cambiar' using errcode = '22023';
  end if;
  if status_value = 'completed' and target.starts_at > statement_timestamp() then
    raise exception 'No puedes completar un evento que aún no inicia' using errcode = '22023';
  end if;
  update public.events set status = status_value where id = target_id;
end;
$$;

-- 6) Cancelar asistencia propia sin filtrar estado si el evento no es visible.
create function public.cancel_event_reservation(target_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  target public.events;
begin
  if not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  select * into target from public.events where id = target_id for update;
  if not found then
    return;
  end if;
  if private.can_see_event(target_id)
     and target.status <> 'cancelled'
     and target.starts_at <= statement_timestamp() then
    raise exception 'No puedes cancelar la asistencia de un evento ya iniciado' using errcode = '22023';
  end if;
  delete from public.event_participants
  where event_id = target_id and user_id = auth.uid();
end;
$$;

-- 7) Detalle compatible con perfiles no descubribles (M3) y sin fugas de bloqueados.
create or replace function public.event_details(target_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', e.id,
    'community_id', e.community_id,
    'title', e.title,
    'description', e.description,
    'location', e.location,
    'starts_at', e.starts_at,
    'ends_at', e.ends_at,
    'status', e.status,
    'capacity', e.capacity,
    'organizer_id', e.organizer_id,
    'organizer', p.display_name,
    'community', c.name,
    'participants', (
      select count(*) from public.event_participants ep
      where ep.event_id = e.id and private.can_see_person(ep.user_id)
    ),
    'seats_taken', (
      select count(*) from public.event_participants ep
      where ep.event_id = e.id
    ),
    'joined', exists (
      select from public.event_participants ep
      where ep.event_id = e.id and ep.user_id = auth.uid()
    ),
    'can_manage', private.can_manage_event(e.id),
    'photo_path', (
      select em.object_path from public.event_media em
      where em.event_id = e.id order by em.id limit 1
    ),
    'post_id', (
      select po.id from public.posts po
      where po.event_id = e.id and private.can_see_post(po.id)
    )
  )
  from public.events e
  join public.profiles p on p.id = e.organizer_id
  join public.communities c on c.id = e.community_id
  where e.id = target_id
    and private.can_see_event(e.id);
$$;

-- 8) Lista paginada de asistentes visibles (respeta bloqueos y perfiles ocultos M3).
create function public.event_participants_page(
  target_id uuid,
  page_size int default 20,
  page_offset int default 0
)
returns table (
  user_id uuid,
  display_name text,
  nickname text,
  avatar_path text,
  joined_at timestamptz
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.can_see_event(target_id) then
    raise exception 'Evento no disponible' using errcode = '42501';
  end if;
  return query
  select p.id, p.display_name, p.nickname, p.avatar_path, ep.joined_at
  from public.event_participants ep
  join public.profiles p on p.id = ep.user_id
  where ep.event_id = target_id
    and private.can_see_person(ep.user_id)
  order by ep.joined_at asc, ep.user_id
  limit greatest(1, least(coalesce(page_size, 20), 50))
  offset greatest(coalesce(page_offset, 0), 0);
end;
$$;

-- 9) Mis planes: upcoming | organized | past.
create function public.my_events(
  scope_value text default 'upcoming',
  page_size int default 20,
  page_offset int default 0
)
returns table (
  id uuid,
  community_id uuid,
  community_name text,
  title text,
  location text,
  starts_at timestamptz,
  ends_at timestamptz,
  status public.event_status,
  capacity integer,
  participants bigint,
  seats_taken bigint,
  photo_path text,
  joined boolean,
  is_organizer boolean,
  can_manage boolean
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  if scope_value is null or scope_value not in ('upcoming', 'organized', 'past') then
    raise exception 'Filtro inválido' using errcode = '22023';
  end if;
  return query
  select
    e.id,
    e.community_id,
    c.name as community_name,
    e.title,
    e.location,
    e.starts_at,
    e.ends_at,
    e.status,
    e.capacity,
    (
      select count(*) from public.event_participants ep
      where ep.event_id = e.id and private.can_see_person(ep.user_id)
    ) as participants,
    (
      select count(*) from public.event_participants ep
      where ep.event_id = e.id
    ) as seats_taken,
    (
      select em.object_path from public.event_media em
      where em.event_id = e.id order by em.id limit 1
    ) as photo_path,
    (ep_self.user_id is not null) as joined,
    (e.organizer_id = auth.uid()) as is_organizer,
    private.can_manage_event(e.id) as can_manage
  from public.events e
  join public.communities c on c.id = e.community_id
  left join public.event_participants ep_self
    on ep_self.event_id = e.id and ep_self.user_id = auth.uid()
  where private.can_see_event(e.id)
    and case scope_value
      when 'upcoming' then
        (ep_self.user_id is not null or e.organizer_id = auth.uid())
        and e.status = 'scheduled'
        and e.ends_at > statement_timestamp()
      when 'organized' then
        e.organizer_id = auth.uid()
      else
        (ep_self.user_id is not null or e.organizer_id = auth.uid())
        and (e.status in ('cancelled', 'completed') or e.ends_at <= statement_timestamp())
    end
  order by
    case when scope_value = 'upcoming' then e.starts_at end asc,
    case when scope_value <> 'upcoming' then e.starts_at end desc,
    e.id
  limit greatest(1, least(coalesce(page_size, 20), 50))
  offset greatest(coalesce(page_offset, 0), 0);
end;
$$;

revoke all on function public.publish_community_event(
  uuid, text, text, text, timestamptz, timestamptz, integer, text
),
public.update_event(
  uuid, text, text, text, timestamptz, timestamptz, integer, text, boolean
),
public.set_event_status(uuid, public.event_status),
public.cancel_event_reservation(uuid),
public.event_details(uuid),
public.event_participants_page(uuid, int, int),
public.my_events(text, int, int)
from public, anon, authenticated;

grant execute on function public.publish_community_event(
  uuid, text, text, text, timestamptz, timestamptz, integer, text
),
public.update_event(
  uuid, text, text, text, timestamptz, timestamptz, integer, text, boolean
),
public.set_event_status(uuid, public.event_status),
public.cancel_event_reservation(uuid),
public.event_details(uuid),
public.event_participants_page(uuid, int, int),
public.my_events(text, int, int)
to authenticated;