begin;
select plan(32);

-- Preparación autocontenida de usuarios sintéticos dentro de la transacción.
do $$
declare
  v_career uuid;
  v_owner uuid := '11111111-1111-4111-8111-111111111101';
  v_member uuid := '11111111-1111-4111-8111-111111111102';
  v_outsider uuid := '11111111-1111-4111-8111-111111111103';
  v_incomplete uuid := '11111111-1111-4111-8111-111111111104';
begin
  select id into strict v_career from public.careers order by code limit 1;

  insert into auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data)
  values
    (v_owner, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'm4_owner@epn.edu.ec', now(), '{}', '{}'),
    (v_member, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'm4_member@epn.edu.ec', now(), '{}', '{}'),
    (v_outsider, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'm4_outsider@epn.edu.ec', now(), '{}', '{}'),
    (v_incomplete, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'm4_incomplete@epn.edu.ec', now(), '{}', '{}');

  update public.profiles
  set display_name = 'M4 Owner', nickname = 'm4_owner_t', career_id = v_career, semester = 4, onboarding_completed_at = now()
  where id = v_owner;

  update public.profiles
  set display_name = 'M4 Hidden Member', nickname = 'm4_member_t', career_id = v_career, semester = 3, onboarding_completed_at = now()
  where id = v_member;

  update public.profile_settings set discoverable = false where user_id = v_member;

  update public.profiles
  set display_name = 'M4 Outsider', nickname = 'm4_outsider_t', career_id = v_career, semester = 2, onboarding_completed_at = now()
  where id = v_outsider;
end $$;

-- 1-2: anon bloqueado.
set local role anon;
select throws_ok($$select * from public.list_communities()$$, '42501', null, 'anon no puede listar comunidades');
select throws_ok($$select public.create_community('Anon Club', '', 'sports', 'institution')$$, '42501', null, 'anon no puede crear comunidades');

-- 3-4: cuenta sin onboarding bloqueada.
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111104","role":"authenticated"}', true);
select throws_ok($$select public.create_community('Incompleto', '', 'sports', 'institution')$$, '42501', null, 'sin onboarding no puede crear');
select is((select count(*)::int from public.list_communities()), 0, 'sin onboarding lista vacío');

-- 5-10: owner crea comunidad pública y privada + validaciones + búsqueda segura.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111101","role":"authenticated"}', true);
select lives_ok(
  $$select set_config('test.pub_id', public.create_community('Club Deportivo M4', 'Entrenamientos semanales', 'sports', 'institution')::text, true)$$,
  'owner crea comunidad pública'
);
select lives_ok(
  $$select set_config('test.priv_id', public.create_community('Lectura Privada M4', 'Solo miembros', 'reading', 'members')::text, true)$$,
  'owner crea comunidad privada'
);
select throws_ok($$select public.create_community('!!!', '', 'sports', 'institution')$$, '22023', null, 'nombre solo signos rechazado');
select throws_ok($$select public.create_community('Tipo malo', '', 'invalid_kind', 'institution')$$, '22023', null, 'kind inválido rechazado');
select is((select count(*)::int from public.list_communities(null, 'M4', true, 20, 0)), 2, 'owner ve sus 2 comunidades M4');
select is((select count(*)::int from public.list_communities(null, '%', false, 20, 0)), 0, 'carácter LIKE % escapado');

-- 11-14: outsider no ve ni se une a comunidad privada.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111103","role":"authenticated"}', true);
select is((select count(*)::int from public.list_communities(null, 'M4', false, 20, 0)), 1, 'outsider solo ve la pública M4');
select is(public.community_details(current_setting('test.priv_id')::uuid), null, 'outsider no ve detalle de privada');
select throws_ok($$select public.join_community(current_setting('test.priv_id')::uuid)$$, '42501', null, 'outsider no puede unirse a privada');
select is((select count(*)::int from public.community_members_page(current_setting('test.priv_id')::uuid)), 0, 'outsider no enumera miembros de privada');

-- 15-19: miembro no descubrible se une de forma idempotente, aparece en la lista y no puede escalar privilegios.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111102","role":"authenticated"}', true);
select lives_ok(
  $$select public.join_community(current_setting('test.pub_id')::uuid); select public.join_community(current_setting('test.pub_id')::uuid);$$,
  'join_community es idempotente'
);
select is((public.community_details(current_setting('test.pub_id')::uuid)->>'member_count')::int, 2, 'conteo real es 2');
select is(
  (select display_name from public.community_members_page(current_setting('test.pub_id')::uuid) where user_id = '11111111-1111-4111-8111-111111111102'),
  'M4 Hidden Member',
  'miembro no descubrible sigue visible en la lista'
);
select throws_ok($$select public.update_community(current_setting('test.pub_id')::uuid, 'Hack', '', 'institution')$$, '42501', null, 'miembro no puede editar comunidad');
select throws_ok($$select public.change_member_role(current_setting('test.pub_id')::uuid, '11111111-1111-4111-8111-111111111102', 'owner')$$, '42501', null, 'miembro no puede escalarse a owner');

-- 20-24: owner no sale sin transferir, edita metadatos y promueve a moderator.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111101","role":"authenticated"}', true);
select throws_ok($$select public.leave_community(current_setting('test.pub_id')::uuid)$$, '22023', null, 'owner no puede salir sin transferir');
select lives_ok($$select public.update_community(current_setting('test.pub_id')::uuid, 'Club Deportivo M4 Editado', 'Nueva descripción', 'institution')$$, 'owner edita comunidad');
select is(public.community_details(current_setting('test.pub_id')::uuid)->>'name', 'Club Deportivo M4 Editado', 'nombre actualizado');
select lives_ok($$select public.change_member_role(current_setting('test.pub_id')::uuid, '11111111-1111-4111-8111-111111111102', 'moderator')$$, 'owner promueve a moderator');

select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111102","role":"authenticated"}', true);
select is(public.community_details(current_setting('test.pub_id')::uuid)->>'viewer_role', 'moderator', 'nuevo rol moderator visible');

-- 25: moderator no puede cambiar rol del owner.
select throws_ok($$select public.change_member_role(current_setting('test.pub_id')::uuid, '11111111-1111-4111-8111-111111111101', 'member')$$, '42501', null, 'moderator no puede degradar al owner');

-- 26-29: transferencia de propiedad mantiene exactamente 1 owner y permite salir al anterior.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111101","role":"authenticated"}', true);
select lives_ok($$select public.change_member_role(current_setting('test.pub_id')::uuid, '11111111-1111-4111-8111-111111111102', 'owner')$$, 'transferencia de owner exitosa');
select is(
  (select count(*)::int from public.community_members where community_id = current_setting('test.pub_id')::uuid and role = 'owner')
  + case when (select owner_id from public.communities where id = current_setting('test.pub_id')::uuid) = '11111111-1111-4111-8111-111111111102' then 10 else 0 end,
  11,
  'exactamente un owner sincronizado con communities.owner_id'
);
select lives_ok($$select public.leave_community(current_setting('test.pub_id')::uuid)$$, 'ex-owner (moderator) puede salir');
select is((public.community_details(current_setting('test.pub_id')::uuid)->>'member_count')::int, 1, 'conteo baja a 1 tras salir el ex-owner');

-- Ajuste de verificación limpia: bloqueos y cambio a privada.
reset role;
insert into public.user_blocks (blocker_id, blocked_id)
values ('11111111-1111-4111-8111-111111111102', '11111111-1111-4111-8111-111111111103');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111103","role":"authenticated"}', true);
select is(public.community_details(current_setting('test.pub_id')::uuid)->>'owner_name', null, 'owner bloqueado oculta su nombre pero la comunidad pública sigue accesible');

select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111102","role":"authenticated"}', true);
select lives_ok($$select public.update_community(current_setting('test.pub_id')::uuid, 'Club Deportivo M4 Editado', 'Ahora privada', 'members')$$, 'nuevo owner cambia visibilidad a members');

select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111103","role":"authenticated"}', true);
select is(public.community_details(current_setting('test.pub_id')::uuid), null, 'al pasar a privada deja de ser visible para externos');

select * from finish();
rollback;