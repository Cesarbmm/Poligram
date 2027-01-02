-- Bloque C (M4): Marketplace estudiantil, hasta 4 fotos privadas por artículo
-- (marketplace-media), búsqueda/filtros, Mis publicaciones y transiciones de estado.

-- 1) Helpers internos y de políticas Storage (esquema private).
create function private.escape_ilike(raw text) returns text
language sql immutable set search_path = '' as $$
  select pg_catalog.replace(
    pg_catalog.replace(
      pg_catalog.replace(raw, '\', '\\'),
      '%', '\%'
    ),
    '_', '\_'
  );
$$;

create function private.unlinked_listing_media(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_member()
    and not exists (select from public.listing_media m where m.object_path = path);
$$;

create function private.can_upload_listing_media(path text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  v_target uuid;
begin
  if not private.is_member() then
    return false;
  end if;
  if path is null or path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$' then
    return false;
  end if;
  v_target := pg_catalog.split_part(path, '/', 1)::uuid;
  if exists (select from public.marketplace_listings l where l.id = v_target) then
    return exists (
      select from public.marketplace_listings l
      where l.id = v_target
        and l.seller_id = auth.uid()
        and l.status in ('available', 'reserved')
        and private.can_see_community(l.community_id)
    );
  end if;
  return true;
end;
$$;

create function private.link_listing_photo(target uuid, path text) returns void
language plpgsql set search_path = '' as $$
declare
  v_mime text;
  v_size bigint;
begin
  if path is null or path !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$' then
    raise exception 'Ruta de imagen inválida' using errcode = '22023';
  end if;
  if pg_catalog.split_part(path, '/', 1) <> target::text then
    raise exception 'La imagen no corresponde a este artículo' using errcode = '22023';
  end if;
  if exists (select from public.listing_media m where m.object_path = path) then
    raise exception 'Imagen ya utilizada' using errcode = '22023';
  end if;

  select o.metadata->>'mimetype',
         case
           when (o.metadata->>'size') ~ '^[0-9]+$' then (o.metadata->>'size')::bigint
         end
  into v_mime, v_size
  from storage.objects o
  where o.name = path
    and o.bucket_id = 'marketplace-media'
    and o.owner_id = auth.uid()::text
  for update;

  if not found then
    raise exception 'Imagen no disponible' using errcode = '42501';
  end if;
  if v_mime is null
     or v_mime not in ('image/jpeg', 'image/png', 'image/webp')
     or v_size is null
     or v_size not between 1 and 5242880 then
    raise exception 'Formato o tamaño de imagen no permitido' using errcode = '22023';
  end if;

  insert into public.listing_media (listing_id, object_path, mime_type, bytes)
  values (target, path, v_mime, v_size::integer);
end;
$$;

revoke all on function private.escape_ilike(text),
  private.unlinked_listing_media(text),
  private.can_upload_listing_media(text),
  private.link_listing_photo(uuid, text)
from public, anon, authenticated;

grant execute on function private.unlinked_listing_media(text),
  private.can_upload_listing_media(text)
to authenticated;

-- 2) Políticas de carga y limpieza de objetos pendientes en marketplace-media.
-- (La lectura de objetos ya enlazados la cubre media_read -> listing_media_visible.)
create policy marketplace_media_upload on storage.objects for insert to authenticated with check (
  bucket_id = 'marketplace-media' and private.can_upload_listing_media(name)
);
create policy marketplace_media_pending_read on storage.objects for select to authenticated using (
  bucket_id = 'marketplace-media'
  and owner_id = (select auth.uid())::text
  and private.unlinked_listing_media(name)
);
create policy marketplace_media_pending_delete on storage.objects for delete to authenticated using (
  bucket_id = 'marketplace-media'
  and owner_id = (select auth.uid())::text
  and private.unlinked_listing_media(name)
);

-- 3) Listado paginado del catálogo con búsqueda, filtros y ordenamiento.
create function public.list_marketplace_listings(
  search_query text default null,
  community_value uuid default null,
  status_value text default 'available',
  min_price_cents integer default null,
  max_price_cents integer default null,
  sort_by text default 'newest',
  page_offset integer default 0,
  page_size integer default 20
) returns table (
  id uuid,
  community_id uuid,
  community_name text,
  seller_id uuid,
  seller_name text,
  seller_nickname text,
  title text,
  description text,
  price_cents integer,
  currency char(3),
  status public.listing_status,
  created_at timestamptz,
  cover_path text,
  media_count integer,
  is_seller boolean
)
language plpgsql stable security definer set search_path = '' as $$
declare
  v_query text := nullif(pg_catalog.btrim(search_query), '');
  v_status text := coalesce(nullif(pg_catalog.btrim(status_value), ''), 'available');
  v_sort text := coalesce(nullif(pg_catalog.btrim(sort_by), ''), 'newest');
  v_limit integer := greatest(1, least(coalesce(page_size, 20), 50));
  v_offset integer := greatest(coalesce(page_offset, 0), 0);
begin
  if not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  if v_status not in ('available', 'reserved', 'sold', 'active', 'all') then
    raise exception 'Filtro de estado inválido' using errcode = '22023';
  end if;
  if v_sort not in ('newest', 'price_asc', 'price_desc') then
    raise exception 'Criterio de ordenamiento inválido' using errcode = '22023';
  end if;
  if (min_price_cents is not null and min_price_cents < 0)
     or (max_price_cents is not null and max_price_cents < 0)
     or (min_price_cents is not null and max_price_cents is not null and min_price_cents > max_price_cents) then
    raise exception 'Rango de precios inválido' using errcode = '22023';
  end if;

  return query
  select
    l.id,
    l.community_id,
    c.name,
    l.seller_id,
    p.display_name,
    p.nickname,
    l.title,
    l.description,
    l.price_cents,
    l.currency,
    l.status,
    l.created_at,
    (
      select lm.object_path
      from public.listing_media lm
      where lm.listing_id = l.id
      order by lm.id
      limit 1
    ) as cover_path,
    (
      select count(*)::integer
      from public.listing_media lm
      where lm.listing_id = l.id
    ) as media_count,
    (l.seller_id = auth.uid()) as is_seller
  from public.marketplace_listings l
  join public.communities c on c.id = l.community_id
  join public.profiles p on p.id = l.seller_id
  where private.can_see_listing(l.id)
    and l.status <> 'withdrawn'
    and (community_value is null or l.community_id = community_value)
    and case v_status
      when 'available' then l.status = 'available'
      when 'reserved' then l.status = 'reserved'
      when 'sold' then l.status = 'sold'
      when 'active' then l.status in ('available', 'reserved')
      else true
    end
    and (min_price_cents is null or l.price_cents >= min_price_cents)
    and (max_price_cents is null or l.price_cents <= max_price_cents)
    and (
      v_query is null
      or l.title ilike '%' || private.escape_ilike(v_query) || '%' escape '\'
      or l.description ilike '%' || private.escape_ilike(v_query) || '%' escape '\'
    )
  order by
    case when v_sort = 'price_asc' then l.price_cents end asc,
    case when v_sort = 'price_desc' then l.price_cents end desc,
    l.created_at desc,
    l.id
  limit v_limit offset v_offset;
end;
$$;

-- 4) Mis publicaciones (incluye retirados y vendidos del usuario actual).
create function public.my_marketplace_listings(
  status_value text default null,
  page_offset integer default 0,
  page_size integer default 20
) returns table (
  id uuid,
  community_id uuid,
  community_name text,
  seller_id uuid,
  seller_name text,
  seller_nickname text,
  title text,
  description text,
  price_cents integer,
  currency char(3),
  status public.listing_status,
  created_at timestamptz,
  cover_path text,
  media_count integer,
  is_seller boolean
)
language plpgsql stable security definer set search_path = '' as $$
declare
  v_status text := nullif(pg_catalog.btrim(status_value), '');
  v_limit integer := greatest(1, least(coalesce(page_size, 20), 50));
  v_offset integer := greatest(coalesce(page_offset, 0), 0);
begin
  if not private.is_member() then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  if v_status is not null and v_status not in ('available', 'reserved', 'sold', 'withdrawn') then
    raise exception 'Estado inválido' using errcode = '22023';
  end if;

  return query
  select
    l.id,
    l.community_id,
    c.name,
    l.seller_id,
    p.display_name,
    p.nickname,
    l.title,
    l.description,
    l.price_cents,
    l.currency,
    l.status,
    l.created_at,
    (
      select lm.object_path
      from public.listing_media lm
      where lm.listing_id = l.id
      order by lm.id
      limit 1
    ) as cover_path,
    (
      select count(*)::integer
      from public.listing_media lm
      where lm.listing_id = l.id
    ) as media_count,
    true as is_seller
  from public.marketplace_listings l
  join public.communities c on c.id = l.community_id
  join public.profiles p on p.id = l.seller_id
  where l.seller_id = auth.uid()
    and private.can_see_listing(l.id)
    and (v_status is null or l.status = v_status::public.listing_status)
  order by l.created_at desc, l.id
  limit v_limit offset v_offset;
end;
$$;

-- 5) Detalle de un artículo (respeta bloqueos, comunidad privada y retirados).
create function public.listing_details(target_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', l.id,
    'community_id', l.community_id,
    'community_name', c.name,
    'seller_id', l.seller_id,
    'seller_name', p.display_name,
    'seller_nickname', p.nickname,
    'seller_avatar_path', p.avatar_path,
    'title', l.title,
    'description', l.description,
    'price_cents', l.price_cents,
    'currency', l.currency,
    'status', l.status,
    'created_at', l.created_at,
    'is_seller', (l.seller_id = auth.uid()),
    'photo_paths', coalesce(
      (
        select jsonb_agg(lm.object_path order by lm.id)
        from public.listing_media lm
        where lm.listing_id = l.id
      ),
      '[]'::jsonb
    )
  )
  from public.marketplace_listings l
  join public.communities c on c.id = l.community_id
  join public.profiles p on p.id = l.seller_id
  where l.id = target_id
    and private.is_member()
    and private.can_see_listing(l.id);
$$;

-- 6) Publicar artículo con hasta 4 imágenes opcionales.
create function public.publish_marketplace_listing(
  community_value uuid,
  title_value text,
  description_value text,
  price_cents_value integer,
  photo_paths_value text[] default '{}'::text[]
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_title text := pg_catalog.btrim(title_value);
  v_description text := pg_catalog.btrim(description_value);
  v_photos text[] := coalesce(photo_paths_value, '{}'::text[]);
  v_photo_count integer := coalesce(pg_catalog.array_length(v_photos, 1), 0);
  v_unique_count integer;
  v_listing_id uuid;
  v_path text;
begin
  if not private.is_member() or community_value is null then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  if not private.can_see_community(community_value) or not exists (
    select from public.community_members m
    where m.community_id = community_value and m.user_id = auth.uid()
  ) then
    raise exception 'Debes pertenecer a la comunidad para publicar aquí' using errcode = '42501';
  end if;
  if v_title is null or pg_catalog.char_length(v_title) not between 3 and 120 then
    raise exception 'Escribe un título de entre 3 y 120 caracteres' using errcode = '22023';
  end if;
  if v_description is null or pg_catalog.char_length(v_description) not between 1 and 5000 then
    raise exception 'Escribe una descripción de entre 1 y 5000 caracteres' using errcode = '22023';
  end if;
  if price_cents_value is null or price_cents_value not between 0 and 10000000 then
    raise exception 'El precio debe estar entre US$ 0.00 y US$ 100 000.00' using errcode = '22023';
  end if;
  if v_photo_count > 4 then
    raise exception 'Puedes adjuntar hasta 4 imágenes' using errcode = '22023';
  end if;

  if v_photo_count > 0 then
    select count(distinct x) into v_unique_count from unnest(v_photos) as x where x is not null;
    if v_unique_count <> v_photo_count then
      raise exception 'Las imágenes no pueden repetirse ni estar vacías' using errcode = '22023';
    end if;
    if v_photos[1] !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/' then
      raise exception 'Ruta de imagen inválida' using errcode = '22023';
    end if;
    v_listing_id := pg_catalog.split_part(v_photos[1], '/', 1)::uuid;
  else
    v_listing_id := gen_random_uuid();
  end if;

  insert into public.marketplace_listings (
    id, community_id, seller_id, title, description, price_cents, currency, status
  )
  values (
    v_listing_id, community_value, auth.uid(), v_title, v_description,
    price_cents_value, 'USD', 'available'
  );

  foreach v_path in array v_photos loop
    perform private.link_listing_photo(v_listing_id, v_path);
  end loop;

  return v_listing_id;
end;
$$;

-- 7) Editar artículo (solo vendedor, mientras esté available o reserved).
create function public.update_marketplace_listing(
  target_id uuid,
  title_value text,
  description_value text,
  price_cents_value integer,
  add_photo_paths_value text[] default '{}'::text[],
  remove_photo_paths_value text[] default '{}'::text[]
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_listing public.marketplace_listings;
  v_title text := pg_catalog.btrim(title_value);
  v_description text := pg_catalog.btrim(description_value);
  v_add text[] := coalesce(add_photo_paths_value, '{}'::text[]);
  v_remove text[] := coalesce(remove_photo_paths_value, '{}'::text[]);
  v_add_count integer := coalesce(pg_catalog.array_length(v_add, 1), 0);
  v_unique_add integer;
  v_remaining_count integer;
  v_path text;
begin
  if not private.is_member() or target_id is null then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;

  select * into v_listing
  from public.marketplace_listings
  where id = target_id
  for update;

  if not found
     or v_listing.seller_id <> auth.uid()
     or not private.can_see_community(v_listing.community_id) then
    raise exception 'No tienes permisos para editar este artículo' using errcode = '42501';
  end if;
  if v_listing.status not in ('available', 'reserved') then
    raise exception 'Solo puedes editar artículos disponibles o reservados' using errcode = '22023';
  end if;
  if v_title is null or pg_catalog.char_length(v_title) not between 3 and 120 then
    raise exception 'Escribe un título de entre 3 y 120 caracteres' using errcode = '22023';
  end if;
  if v_description is null or pg_catalog.char_length(v_description) not between 1 and 5000 then
    raise exception 'Escribe una descripción de entre 1 y 5000 caracteres' using errcode = '22023';
  end if;
  if price_cents_value is null or price_cents_value not between 0 and 10000000 then
    raise exception 'El precio debe estar entre US$ 0.00 y US$ 100 000.00' using errcode = '22023';
  end if;

  if v_add_count > 0 then
    select count(distinct x) into v_unique_add from unnest(v_add) as x where x is not null;
    if v_unique_add <> v_add_count then
      raise exception 'Las imágenes no pueden repetirse ni estar vacías' using errcode = '22023';
    end if;
  end if;

  if coalesce(pg_catalog.array_length(v_remove, 1), 0) > 0 then
    delete from public.listing_media
    where listing_id = target_id
      and object_path = any(v_remove);
  end if;

  select count(*)::integer into v_remaining_count
  from public.listing_media
  where listing_id = target_id;

  if v_remaining_count + v_add_count > 4 then
    raise exception 'Puedes adjuntar hasta 4 imágenes' using errcode = '22023';
  end if;

  foreach v_path in array v_add loop
    perform private.link_listing_photo(target_id, v_path);
  end loop;

  update public.marketplace_listings
  set title = v_title,
      description = v_description,
      price_cents = price_cents_value
  where id = target_id;
end;
$$;

-- 8) Transiciones explícitas de estado del artículo (solo vendedor).
create function public.set_listing_status(
  target_id uuid,
  status_value public.listing_status
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_listing public.marketplace_listings;
begin
  if not private.is_member() or target_id is null then
    raise exception 'Acceso no autorizado' using errcode = '42501';
  end if;
  if status_value is null then
    raise exception 'Estado inválido' using errcode = '22023';
  end if;

  select * into v_listing
  from public.marketplace_listings
  where id = target_id
  for update;

  if not found
     or v_listing.seller_id <> auth.uid()
     or not private.can_see_community(v_listing.community_id) then
    raise exception 'No tienes permisos para actualizar este artículo' using errcode = '42501';
  end if;

  if v_listing.status = status_value then
    return;
  end if;
  if v_listing.status = 'sold' then
    raise exception 'Un artículo vendido no puede cambiar de estado' using errcode = '22023';
  end if;
  if v_listing.status = 'withdrawn' and status_value <> 'available' then
    raise exception 'Reactiva el artículo antes de cambiarlo a otro estado' using errcode = '22023';
  end if;

  update public.marketplace_listings
  set status = status_value
  where id = target_id;
end;
$$;

revoke all on function public.list_marketplace_listings(text, uuid, text, integer, integer, text, integer, integer),
  public.my_marketplace_listings(text, integer, integer),
  public.listing_details(uuid),
  public.publish_marketplace_listing(uuid, text, text, integer, text[]),
  public.update_marketplace_listing(uuid, text, text, integer, text[], text[]),
  public.set_listing_status(uuid, public.listing_status)
from public, anon;

grant execute on function public.list_marketplace_listings(text, uuid, text, integer, integer, text, integer, integer),
  public.my_marketplace_listings(text, integer, integer),
  public.listing_details(uuid),
  public.publish_marketplace_listing(uuid, text, text, integer, text[]),
  public.update_marketplace_listing(uuid, text, text, integer, text[], text[]),
  public.set_listing_status(uuid, public.listing_status)
to authenticated;