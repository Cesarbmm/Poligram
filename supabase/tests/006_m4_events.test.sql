begin;
select plan(34);

-- Setup aislado dentro de transacción revertida.
do $$
declare
  unit_id uuid;
  v_career_id uuid;
  org_id uuid := gen_random_uuid();
  b_id uuid := gen_random_uuid();
  c_id uuid := gen_random_uuid();
  d_id uuid := gen_random_uuid();
  hidden_id uuid := gen_random_uuid();
  pub_id uuid := gen_random_uuid();
begin
  select id into v_career_id from public.careers limit 1;
  if v_career_id is null then
    insert into public.academic_units (code, name)
    values ('TEST_M4B', 'Unidad Test M4B')
    returning id into unit_id;
    insert into public.careers (unit_id, code, name, modality, admission_2026_b)
    values (unit_id, 'CAR_M4B', 'Carrera Test M4B', 'presential', true)
    returning id into v_career_id;
  end if;

  insert into auth.users (id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values
    (org_id, 'authenticated', 'authenticated', 'org_m4b@epn.edu.ec', now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (b_id, 'authenticated', 'authenticated', 'b_m4b@epn.edu.ec', now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (c_id, 'authenticated', 'authenticated', 'c_m4b@epn.edu.ec', now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (d_id, 'authenticated', 'authenticated', 'd_m4b@epn.edu.ec', now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (hidden_id, 'authenticated', 'authenticated', 'hidden_m4b@epn.edu.ec', now(), '{}'::jsonb, '{}'::jsonb, now(), now());

update public.profiles set display_name = 'Org M4B', nickname = 'org_m4b', career_id = v_career_id, semester = 5, onboarding_completed_at = now() where id = org_id;
update public.profiles set display_name = 'Student B', nickname = 'stu_b_m4b', career_id = v_career_id, semester = 3, onboarding_completed_at = now() where id = b_id;
update public.profiles set display_name = 'Student C', nickname = 'stu_c_m4b', career_id = v_career_id, semester = 4, onboarding_completed_at = now() where id = c_id;
update public.profiles set display_name = 'Student D', nickname = 'stu_d_m4b', career_id = v_career_id, semester = 6, onboarding_completed_at = now() where id = d_id;
update public.profiles set display_name = 'Hidden A', nickname = 'hid_a_m4b', career_id = v_career_id, semester = 7, onboarding_completed_at = now() where id = hidden_id;
update public.profile_settings set discoverable = false where user_id = hidden_id;

  insert into public.communities (id, owner_id, slug, name, description, kind, visibility)
  values (pub_id, org_id, 'club-m4b-' || substr(pub_id::text, 1, 8), 'Club M4B', 'Comunidad de prueba B', 'sports', 'institution');

  insert into public.community_members (community_id, user_id, role)
  values
    (pub_id, org_id, 'owner'),
    (pub_id, b_id, 'member'),
    (pub_id, c_id, 'member'),
    (pub_id, d_id, 'member'),
    (pub_id, hidden_id, 'member');

  perform pg_catalog.set_config('test.org', org_id::text, true);
  perform pg_catalog.set_config('test.b', b_id::text, true);
  perform pg_catalog.set_config('test.c', c_id::text, true);
  perform pg_catalog.set_config('test.d', d_id::text, true);
  perform pg_catalog.set_config('test.hidden', hidden_id::text, true);
  perform pg_catalog.set_config('test.pub_id', pub_id::text, true);
end;
$$;

-- Helper local para cambiar sesión JWT en la transacción:
set local role authenticated;
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.org'), 'role', 'authenticated')::text, true);

-- 1) Crear evento con cupo 2
select lives_ok(
  $$select pg_catalog.set_config('test.ev_id', public.publish_community_event(
    current_setting('test.pub_id')::uuid, 'Torneo M4B', 'Descripción inicial', 'Canchas EPN',
    now() + interval '2 days', now() + interval '2 days 2 hours', 2, null
  )::text, true)$$,
  'organizador crea evento con cupo 2'
);

-- 2) Usuario con perfil oculto (discoverable = false) crea evento
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.hidden'), 'role', 'authenticated')::text, true);
select lives_ok(
  $$select pg_catalog.set_config('test.ev_hidden_id', public.publish_community_event(
    current_setting('test.pub_id')::uuid, 'Charla Privada', 'Descripción oculta', 'Auditorio',
    now() + interval '3 days', now() + interval '3 days 1 hour', null, null
  )::text, true)$$,
  'organizador no descubrible crea evento'
);

-- 3) Otro estudiante ve el detalle del organizador no descubrible (regresión M3 corregida)
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select is(
  public.event_details(current_setting('test.ev_hidden_id')::uuid)->>'organizer',
  'Hidden A',
  'event_details devuelve organizador aunque discoverable sea false'
);

-- 4) Cupo 0 rechazado
select throws_ok(
  $$select public.publish_community_event(
    current_setting('test.pub_id')::uuid, 'Inválido', 'Desc', 'Lugar',
    now() + interval '2 days', now() + interval '2 days 1 hour', 0, null
  )$$,
  '22023', null, 'rechaza cupo igual a 0'
);

-- 5) B reserva cupo 1
select lives_ok($$select public.reserve_event(current_setting('test.ev_id')::uuid)$$, 'B reserva cupo 1');

-- 6) C reserva cupo 2
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.c'), 'role', 'authenticated')::text, true);
select lives_ok($$select public.reserve_event(current_setting('test.ev_id')::uuid)$$, 'C reserva cupo 2');

-- 7) D no puede reservar (lleno)
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.d'), 'role', 'authenticated')::text, true);
select throws_ok($$select public.reserve_event(current_setting('test.ev_id')::uuid)$$, '22023', null, 'rechaza reserva sin cupos');

-- 8, 9, 10) Contadores vistos por B
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select is((public.event_details(current_setting('test.ev_id')::uuid)->>'participants')::int, 2, 'participants = 2');
select is((public.event_details(current_setting('test.ev_id')::uuid)->>'seats_taken')::int, 2, 'seats_taken = 2');
select is((public.event_details(current_setting('test.ev_id')::uuid)->>'joined')::boolean, true, 'joined = true para B');

-- 11) B (miembro común) no puede editar ni cambiar estado
select throws_ok(
  $$select public.update_event(
    current_setting('test.ev_id')::uuid, 'Hack', 'Desc', 'Lugar',
    now() + interval '2 days', now() + interval '2 days 2 hours', 5, null, false
  )$$,
  '42501', null, 'miembro no puede editar evento ajeno'
);
-- 12)
select throws_ok(
  $$select public.set_event_status(current_setting('test.ev_id')::uuid, 'cancelled')$$,
  '42501', null, 'miembro no puede cancelar evento ajeno'
);

-- 13) Organizador no puede bajar cupo por debajo de asistentes confirmados
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.org'), 'role', 'authenticated')::text, true);
select throws_ok(
  $$select public.update_event(
    current_setting('test.ev_id')::uuid, 'Torneo M4B', 'Desc', 'Canchas EPN',
    now() + interval '2 days', now() + interval '2 days 2 hours', 1, null, false
  )$$,
  '22023', null, 'no permite bajar cupo debajo de confirmados'
);

-- 14) Organizador edita y sube cupo a 3
select lives_ok(
  $$select public.update_event(
    current_setting('test.ev_id')::uuid, 'Torneo M4B Editado', 'Descripción editada', 'Coliseo',
    now() + interval '2 days', now() + interval '2 days 3 hours', 3, null, false
  )$$,
  'organizador edita evento y sube cupo a 3'
);

-- 15) Anuncio en posts sincronizado
select is(
  (select body from public.posts where event_id = current_setting('test.ev_id')::uuid),
  'Descripción editada',
  'anuncio del evento sincronizado tras editar'
);

-- 16) Ahora D puede reservar el cupo 3
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.d'), 'role', 'authenticated')::text, true);
select lives_ok($$select public.reserve_event(current_setting('test.ev_id')::uuid)$$, 'D reserva cupo 3 tras ampliar');

-- 17, 18, 19) B cancela su asistencia
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select lives_ok($$select public.cancel_event_reservation(current_setting('test.ev_id')::uuid)$$, 'B cancela su asistencia');
select is((public.event_details(current_setting('test.ev_id')::uuid)->>'participants')::int, 2, 'participants baja a 2 tras cancelar B');
select is((public.event_details(current_setting('test.ev_id')::uuid)->>'joined')::boolean, false, 'joined = false tras cancelar B');

-- B bloquea a C y se promueve a B como moderator (para probar ambos comportamientos)
reset role;
insert into public.user_blocks (blocker_id, blocked_id)
values (current_setting('test.b')::uuid, current_setting('test.c')::uuid);
update public.community_members set role = 'moderator'
where community_id = current_setting('test.pub_id')::uuid and user_id = current_setting('test.b')::uuid;

-- 20, 21, 22) Bloqueo oculta identidad pero mantiene seats_taken real
set local role authenticated;
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select is((public.event_details(current_setting('test.ev_id')::uuid)->>'participants')::int, 1, 'participants oculta al usuario bloqueado');
select is((public.event_details(current_setting('test.ev_id')::uuid)->>'seats_taken')::int, 2, 'seats_taken mantiene ocupados reales');
select is((select count(*)::int from public.event_participants_page(current_setting('test.ev_id')::uuid)), 1, 'lista de asistentes oculta al usuario bloqueado');

-- 23) Mis planes (upcoming) contiene el evento para C
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.c'), 'role', 'authenticated')::text, true);
select ok(
  exists (select from public.my_events('upcoming') where id = current_setting('test.ev_id')::uuid),
  'evento aparece en upcoming para asistente C'
);

-- 24) Moderador cancela evento
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select lives_ok($$select public.set_event_status(current_setting('test.ev_id')::uuid, 'cancelled')$$, 'moderador cancela evento');

-- 25) No permite reservar un evento cancelado
select throws_ok($$select public.reserve_event(current_setting('test.ev_id')::uuid)$$, '22023', null, 'no permite reservar evento cancelado');

-- 26) Evento cancelado aparece en past para asistente C
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.c'), 'role', 'authenticated')::text, true);
select ok(
  exists (select from public.my_events('past') where id = current_setting('test.ev_id')::uuid),
  'evento cancelado aparece en past para C'
);

-- 27) No permite reabrir evento cancelado
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.b'), 'role', 'authenticated')::text, true);
select throws_ok($$select public.set_event_status(current_setting('test.ev_id')::uuid, 'scheduled')$$, '22023', null, 'no permite reabrir evento cancelado');

-- 28) No permite completar evento futuro
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.hidden'), 'role', 'authenticated')::text, true);
select throws_ok($$select public.set_event_status(current_setting('test.ev_hidden_id')::uuid, 'completed')$$, '22023', null, 'no permite completar evento que no ha iniciado');

-- 29, 30, 31) Permisos de subida de event-media
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.d'), 'role', 'authenticated')::text, true);
select is(
  private.can_upload_event_media(current_setting('test.ev_hidden_id') || '/11111111-1111-4111-8111-111111111111.jpg'),
  false,
  'usuario sin permisos no puede subir media a evento ajeno'
);
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.hidden'), 'role', 'authenticated')::text, true);
select is(
  private.can_upload_event_media(current_setting('test.ev_hidden_id') || '/11111111-1111-4111-8111-111111111111.jpg'),
  true,
  'organizador sí puede subir media a su evento'
);
select is(
  private.can_upload_event_media('malformed/path.jpg'),
  false,
  'rechaza ruta malformada en event-media'
);

-- 32) Ruta de imagen inválida en publish_community_event
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.org'), 'role', 'authenticated')::text, true);
select throws_ok(
  $$select public.publish_community_event(
    current_setting('test.pub_id')::uuid, 'Foto mala', 'Desc', 'Lugar',
    now() + interval '2 days', now() + interval '2 days 1 hour', null, 'bad-path.jpg'
  )$$,
  '22023', null, 'rechaza photo_path inválido'
);

-- 33) Filtro inválido en my_events
select throws_ok($$select * from public.my_events('invalid')$$, '22023', null, 'rechaza scope inválido en my_events');

-- 34) Completar evento ya iniciado
reset role;
update public.events
set starts_at = now() - interval '2 hours', ends_at = now() + interval '1 hour'
where id = current_setting('test.ev_hidden_id')::uuid;
set local role authenticated;
select pg_catalog.set_config('request.jwt.claims', json_build_object('sub', current_setting('test.hidden'), 'role', 'authenticated')::text, true);
select lives_ok($$select public.set_event_status(current_setting('test.ev_hidden_id')::uuid, 'completed')$$, 'organizador completa evento ya iniciado');

reset role;
select * from finish();
rollback;