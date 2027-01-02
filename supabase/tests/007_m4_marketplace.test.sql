begin;
select plan(30);

do $$
declare
  v_unit_id uuid;
  v_career_id uuid;
  v_a uuid := 'aaaaaaaa-0000-4000-8000-000000000001';
  v_b uuid := 'aaaaaaaa-0000-4000-8000-000000000002';
  v_c uuid := 'aaaaaaaa-0000-4000-8000-000000000003';
  v_d uuid := 'aaaaaaaa-0000-4000-8000-000000000004';
  v_pub_id uuid := 'bbbbbbbb-0000-4000-8000-000000000001';
  v_priv_id uuid := 'bbbbbbbb-0000-4000-8000-000000000002';
begin
  select id into v_career_id from public.careers limit 1;
  if v_career_id is null then
    insert into public.academic_units (code, name)
    values ('TEST_MP', 'Facultad Test MP')
    returning id into v_unit_id;

    insert into public.careers (unit_id, code, name, modality, admission_2026_b)
    values (v_unit_id, 'TEST_MPC', 'Carrera Test MP', 'presential', true)
    returning id into v_career_id;
  end if;

  insert into auth.users (id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values
    (v_a, 'authenticated', 'authenticated', 'mp_a@epn.edu.ec', now(), '{}', '{}', now(), now()),
    (v_b, 'authenticated', 'authenticated', 'mp_b@epn.edu.ec', now(), '{}', '{}', now(), now()),
    (v_c, 'authenticated', 'authenticated', 'mp_c@epn.edu.ec', now(), '{}', '{}', now(), now()),
    (v_d, 'authenticated', 'authenticated', 'mp_d@epn.edu.ec', now(), '{}', '{}', now(), now());

  insert into public.profiles (id, display_name, nickname, career_id, semester, status, onboarding_completed_at)
  values
    (v_a, 'Vendedor A', 'mp_vendedor_a', v_career_id, 4, 'active', now()),
    (v_b, 'Comprador B', 'mp_comprador_b', v_career_id, 3, 'active', now()),
    (v_c, 'Bloqueado C', 'mp_bloqueado_c', v_career_id, 2, 'active', now()),
    (v_d, 'Externo D', 'mp_externo_d', v_career_id, 5, 'active', now())
  on conflict (id) do update set
    display_name = excluded.display_name,
    nickname = excluded.nickname,
    career_id = excluded.career_id,
    semester = excluded.semester,
    status = excluded.status,
    onboarding_completed_at = excluded.onboarding_completed_at;

  insert into public.communities (id, owner_id, slug, name, description, kind, visibility)
  values
    (v_pub_id, v_a, 'mp-publico-test', 'Mercado Público Test', 'Compraventa campus', 'marketplace', 'institution'),
    (v_priv_id, v_a, 'mp-privado-test', 'Mercado Privado Test', 'Solo miembros', 'marketplace', 'members');

  insert into public.community_members (community_id, user_id, role)
  values
    (v_pub_id, v_a, 'owner'),
    (v_pub_id, v_b, 'member'),
    (v_pub_id, v_c, 'member'),
    (v_priv_id, v_a, 'owner');

  insert into public.user_blocks (blocker_id, blocked_id)
  values (v_a, v_c);

  perform pg_catalog.set_config('test.a', v_a::text, true);
  perform pg_catalog.set_config('test.b', v_b::text, true);
  perform pg_catalog.set_config('test.c', v_c::text, true);
  perform pg_catalog.set_config('test.d', v_d::text, true);
  perform pg_catalog.set_config('test.pub_id', v_pub_id::text, true);
  perform pg_catalog.set_config('test.priv_id', v_priv_id::text, true);
end;
$$;

set local role authenticated;

-- 1) A publica artículo en comunidad pública
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.a'), 'role', 'authenticated')::text, true);
select pg_catalog.set_config(
  'test.l1',
  public.publish_marketplace_listing(
    current_setting('test.pub_id')::uuid,
    'Libro de Cálculo',
    'Edición 8 en excelente estado',
    1200,
    '{}'::text[]
  )::text,
  true
);
select ok(current_setting('test.l1', true) <> '', 'vendedor publica artículo en comunidad pública');

-- 2) Rechaza precio negativo
select throws_ok(
  $$select public.publish_marketplace_listing(current_setting('test.pub_id')::uuid, 'Item inválido', 'Descripción', -100, '{}'::text[])$$,
  '22023', null, 'rechaza precio negativo'
);

-- 3) D no puede publicar en comunidad privada sin membresía
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.d'), 'role', 'authenticated')::text, true);
select throws_ok(
  $$select public.publish_marketplace_listing(current_setting('test.priv_id')::uuid, 'Item no autorizado', 'Descripción', 500, '{}'::text[])$$,
  '42501', null, 'no miembro no puede publicar en comunidad privada'
);

-- 4) Rechaza título corto
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.a'), 'role', 'authenticated')::text, true);
select throws_ok(
  $$select public.publish_marketplace_listing(current_setting('test.pub_id')::uuid, 'Hi', 'Descripción', 500, '{}'::text[])$$,
  '22023', null, 'rechaza título menor a 3 caracteres'
);

-- 5) Rechaza más de 4 fotos
select throws_ok(
  $$select public.publish_marketplace_listing(
    current_setting('test.pub_id')::uuid,
    'Artículo muchas fotos',
    'Descripción',
    500,
    array[
      '11111111-1111-4111-8111-111111111111/00000000-0000-4000-8000-000000000001.jpg',
      '11111111-1111-4111-8111-111111111111/00000000-0000-4000-8000-000000000002.jpg',
      '11111111-1111-4111-8111-111111111111/00000000-0000-4000-8000-000000000003.jpg',
      '11111111-1111-4111-8111-111111111111/00000000-0000-4000-8000-000000000004.jpg',
      '11111111-1111-4111-8111-111111111111/00000000-0000-4000-8000-000000000005.jpg'
    ]
  )$$,
  '22023', null, 'rechaza más de 4 imágenes al publicar'
);

-- 6, 7) B ve el artículo en listado y detalle
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select ok(
  exists (select from public.list_marketplace_listings() where id = current_setting('test.l1')::uuid),
  'comprador ve artículo disponible en el catálogo'
);
select is(
  (public.listing_details(current_setting('test.l1')::uuid)->>'is_seller')::boolean,
  false,
  'detalle marca is_seller=false para comprador'
);

-- 8, 9) C (bloqueado por A) no ve el artículo
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.c'), 'role', 'authenticated')::text, true);
select is(
  exists (select from public.list_marketplace_listings() where id = current_setting('test.l1')::uuid),
  false,
  'usuario bloqueado no ve artículo en el catálogo'
);
select is(
  public.listing_details(current_setting('test.l1')::uuid),
  null::jsonb,
  'usuario bloqueado recibe null en detalle'
);

-- 10, 11, 12) Artículo en comunidad privada oculto a no miembro D
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.a'), 'role', 'authenticated')::text, true);
select pg_catalog.set_config(
  'test.l_priv',
  public.publish_marketplace_listing(
    current_setting('test.priv_id')::uuid,
    'Apuntes privados',
    'Solo grupo cerrado',
    0,
    '{}'::text[]
  )::text,
  true
);
select ok(current_setting('test.l_priv', true) <> '', 'vendedor publica artículo gratis en comunidad privada');

select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.d'), 'role', 'authenticated')::text, true);
select is(
  exists (select from public.list_marketplace_listings() where id = current_setting('test.l_priv')::uuid),
  false,
  'no miembro no ve artículo privado en catálogo'
);
select is(
  public.listing_details(current_setting('test.l_priv')::uuid),
  null::jsonb,
  'no miembro recibe null en detalle de artículo privado'
);

-- 13, 14) B no puede editar ni cambiar estado de artículo ajeno
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select throws_ok(
  $$select public.update_marketplace_listing(current_setting('test.l1')::uuid, 'Hack', 'Hack', 10, '{}'::text[], '{}'::text[])$$,
  '42501', null, 'no vendedor no puede editar artículo ajeno'
);
select throws_ok(
  $$select public.set_listing_status(current_setting('test.l1')::uuid, 'sold')$$,
  '42501', null, 'no vendedor no puede cambiar estado de artículo ajeno'
);

-- 15, 16, 17) A edita título y precio
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.a'), 'role', 'authenticated')::text, true);
select lives_ok(
  $$select public.update_marketplace_listing(current_setting('test.l1')::uuid, 'Calculadora Casio', 'Científica fx-991', 1550, '{}'::text[], '{}'::text[])$$,
  'vendedor edita título y precio'
);
select is(
  public.listing_details(current_setting('test.l1')::uuid)->>'title',
  'Calculadora Casio',
  'detalle refleja título actualizado'
);
select is(
  (public.listing_details(current_setting('test.l1')::uuid)->>'price_cents')::integer,
  1550,
  'detalle refleja precio actualizado'
);

-- 18, 19) Búsqueda segura con comodines escapados y rango de precios
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select is(
  (select count(*)::integer from public.list_marketplace_listings('%_')),
  0,
  'comodines LIKE quedan escapados en búsqueda'
);
select ok(
  exists (
    select from public.list_marketplace_listings('Casio', null, 'available', 1500, 1600, 'price_asc', 0, 20)
    where id = current_setting('test.l1')::uuid
  ),
  'filtro por texto y rango de precios encuentra el artículo'
);

-- 20, 21) Reserva visible en active pero no en available
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.a'), 'role', 'authenticated')::text, true);
select lives_ok(
  $$select public.set_listing_status(current_setting('test.l1')::uuid, 'reserved')$$,
  'vendedor marca artículo como reservado'
);
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select ok(
  exists (select from public.list_marketplace_listings(null, null, 'active') where id = current_setting('test.l1')::uuid)
  and not exists (select from public.list_marketplace_listings(null, null, 'available') where id = current_setting('test.l1')::uuid),
  'artículo reservado aparece en active y no en available'
);

-- 22, 23, 24) Retirado oculto a comprador y visible en Mis publicaciones
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.a'), 'role', 'authenticated')::text, true);
select lives_ok(
  $$select public.set_listing_status(current_setting('test.l1')::uuid, 'withdrawn')$$,
  'vendedor retira artículo'
);
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select ok(
  not exists (select from public.list_marketplace_listings(null, null, 'all') where id = current_setting('test.l1')::uuid)
  and public.listing_details(current_setting('test.l1')::uuid) is null,
  'artículo retirado queda oculto para otros usuarios'
);
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.a'), 'role', 'authenticated')::text, true);
select ok(
  exists (select from public.my_marketplace_listings('withdrawn') where id = current_setting('test.l1')::uuid),
  'vendedor ve su artículo retirado en my_marketplace_listings'
);

-- 25, 26, 27) Reactivar, marcar vendido y bloquear reapertura desde sold
select lives_ok(
  $$select public.set_listing_status(current_setting('test.l1')::uuid, 'available')$$,
  'vendedor reactiva artículo retirado'
);
select lives_ok(
  $$select public.set_listing_status(current_setting('test.l1')::uuid, 'sold')$$,
  'vendedor marca artículo como vendido'
);
select throws_ok(
  $$select public.set_listing_status(current_setting('test.l1')::uuid, 'available')$$,
  '22023', null, 'no permite cambiar estado desde sold'
);

-- 28, 29, 30) Permisos de subida en marketplace-media
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select is(
  private.can_upload_listing_media(current_setting('test.l_priv') || '/11111111-1111-4111-8111-111111111111.jpg'),
  false,
  'usuario distinto al vendedor no puede subir media a artículo ajeno'
);
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.a'), 'role', 'authenticated')::text, true);
select is(
  private.can_upload_listing_media(current_setting('test.l_priv') || '/11111111-1111-4111-8111-111111111111.jpg'),
  true,
  'vendedor sí puede subir media a su artículo disponible'
);
select is(
  private.can_upload_listing_media(current_setting('test.l1') || '/11111111-1111-4111-8111-111111111111.jpg'),
  false,
  'vendedor no puede subir media a un artículo ya vendido'
);

select * from finish();
rollback;