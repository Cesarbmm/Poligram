-- The seed command supplies fixture_users from the local Auth admin API.
begin;
create temp table seed_users as
select ord::int n, item::uuid id
from jsonb_array_elements_text(:'fixture_users'::jsonb) with ordinality as a(item, ord);

create temp table seed_careers as
select id, level_count, row_number() over (order by code)::int n from public.careers;
create temp table seed_interests as
select id, row_number() over (order by category, slug)::int n, category from public.interests;
create temp table seed_communities as
select n, md5('poligram:community:' || n)::uuid id from generate_series(1, 12) n;
create temp table seed_events as
select n, md5('poligram:event:' || n)::uuid id from generate_series(1, 30) n;
create temp table seed_posts as
select n, md5('poligram:post:' || n)::uuid id from generate_series(1, 200) n;
create temp table seed_conversations as
select n, md5('poligram:conversation:' || n)::uuid id from generate_series(1, 32) n;

update public.profiles p set
  display_name = case u.n when 2 then 'Dani · Deportes' when 3 then 'Alex · Amistades'
    when 4 then 'Sam · Comunidad' when 5 then 'Cris · Privacidad' else 'Estudiante de prueba ' || u.n end,
  nickname = 'prueba_' || lpad(u.n::text, 3, '0'),
  career_id = c.id, semester = 1 + u.n % c.level_count,
  onboarding_completed_at = coalesce(p.onboarding_completed_at, now())
from seed_users u join seed_careers c on c.n = 1 + (u.n / 5) % 24
where u.n > 1 and p.id = u.id and p.nickname is null;

update public.profiles p set avatar_path = p.id::text || '/muestra.png'
from seed_users u where u.n = 2 and p.id = u.id and p.avatar_path is null;
update public.profiles p set cover_path = p.id::text || '/muestra.png'
from seed_users u where u.n = 4 and p.id = u.id and p.cover_path is null;

insert into public.user_interests (user_id, interest_id)
select u.id, i.id
from seed_users u cross join seed_interests i
where u.n > 1 and ((u.n + i.n) % 11 in (0, 1) or (u.n = 2 and i.category = 'sports'))
on conflict do nothing;

insert into public.friendships (user_low, user_high, requested_by, status, responded_at)
select least(a.id,b.id), greatest(a.id,b.id), a.id, 'accepted', now()
from (
  select a.n left_n, b.n right_n from seed_users a join seed_users b on a.n < b.n
  where a.n > 1 and b.n - a.n in (1, 3, 5)
  order by ((a.n - 2) / 12 = (b.n - 2) / 12) desc, md5(a.n::text || ':' || b.n) limit 300
) pairs join seed_users a on a.n = pairs.left_n join seed_users b on b.n = pairs.right_n
on conflict do nothing;

insert into public.friendships (user_low, user_high, requested_by)
select least(a.id,b.id), greatest(a.id,b.id), a.id
from seed_users a cross join seed_users b where a.n = 30 and b.n in (2, 3)
on conflict do nothing;
insert into public.user_blocks (blocker_id, blocked_id)
select a.id, b.id from seed_users a cross join seed_users b where a.n = 5 and b.n = 7
on conflict do nothing;
update public.profile_settings set discoverable = false where user_id = (select id from seed_users where n = 117);
update public.profiles set status = 'suspended' where id = (select id from seed_users where n = 120);

insert into public.communities (id, owner_id, slug, name, description, kind, visibility)
select c.id, u.id, 'demo-comunidad-' || c.n,
  (array['Compra y venta','Fútbol en el campus','Club de lectura','Laboratorio de proyectos',
         'Cine politécnico','Senderismo universitario','Intercambio de libros','Club de matemática',
         'Música en el campus','Básquet','Grupo de programación','Taller de escritura'])[c.n],
  'Comunidad ficticia para pruebas de Poligram',
  (array['marketplace','sports','reading','academic','culture','sports',
         'marketplace','academic','culture','sports','academic','reading']::public.community_kind[])[c.n],
  case when c.n % 4 = 0 then 'members'::public.community_visibility else 'institution' end
from seed_communities c join seed_users u on u.n = 4
on conflict do nothing;

insert into public.community_members (community_id, user_id, role)
select c.id, u.id, case when u.n = 4 then 'owner'::public.community_role else 'member' end
from seed_communities c cross join seed_users u
where u.n = 4 or (u.n between 2 and 119 and ((u.n + c.n) % 12 in (1,2) or (c.n = 2 and u.n = 2)))
on conflict do nothing;

insert into public.events (id, community_id, organizer_id, title, location, starts_at, ends_at, capacity, status)
select e.id, c.id, u.id, 'Encuentro de ' || co.name || ' · ' || e.n, 'Campus EPN · punto de reunión',
  date_trunc('day',now()) + make_interval(days => e.n - 8, hours => 16),
  date_trunc('day',now()) + make_interval(days => e.n - 8, hours => 18),
  case when e.n = 9 then 1 else 12 + e.n % 20 end,
  case when e.n <= 7 then 'completed'::public.event_status else 'scheduled' end
from seed_events e join seed_communities c on c.n = 1 + e.n % 12
join public.communities co on co.id = c.id join seed_users u on u.n = 4
on conflict do nothing;

insert into public.event_participants (event_id, user_id)
select e.id, u.id from seed_events e cross join seed_users u
where u.n between 2 and 11 and (u.n + e.n) % 4 = 0 and e.n <> 9
on conflict do nothing;

insert into public.posts (id, author_id, community_id, event_id, audience, body, published_at)
select p.id, u.id, e.community_id, e.id,
  case when e.id is not null then 'community'::public.audience
    when p.n = 31 then 'self' when p.n % 11 = 0 then 'friends' else 'institution' end,
  case when e.id is not null then e.title || '. Consulta el horario y el punto de encuentro.'
    else (array['Estamos armando un grupo de estudio para esta semana.',
      '¿Alguien se anima a compartir sus apuntes del último taller?',
      'Compartimos una foto de nuestra actividad universitaria.',
      'Quedó una plaza para el grupo de práctica del viernes.',
      'Una idea para conversar en nuestro próximo encuentro. ¿Qué opinan?'])[1 + p.n % 5]
    end,
  now() - make_interval(hours => p.n * 2)
from seed_posts p left join seed_events se on se.n = p.n
left join public.events e on e.id = se.id
join seed_users u on u.n = case when e.id is not null then 4 when p.n = 31 then 2 else 2 + (p.n * 7 % 118) end
on conflict do nothing;

insert into public.post_tags (post_id, interest_id)
select p.id, i.id from seed_posts p join seed_interests i on (p.n + i.n) % 17 = 0
on conflict do nothing;

insert into public.post_media (post_id, object_path, mime_type, bytes)
select p.id, p.id::text || '/muestra.png', 'image/png', :fixture_image_bytes
from seed_posts p where p.n in (31,32,33) on conflict do nothing;

insert into public.event_media (event_id, object_path, mime_type, bytes)
select e.id, e.id::text || '/muestra.png', 'image/png', :fixture_image_bytes
from seed_events e where e.n in (9,10) on conflict do nothing;

insert into public.marketplace_listings (id, community_id, seller_id, title, description, price_cents, status)
select md5('poligram:listing:' || g.n)::uuid, c.id, u.id,
  (array['Libro de cálculo','Calculadora','Material de dibujo','Cuaderno de laboratorio'])[1 + g.n % 4] || ' · ' || g.n,
  'Artículo ficticio para validar el catálogo', 200 + g.n * 125,
  case when g.n % 7 = 0 then 'sold'::public.listing_status else 'available' end
from generate_series(1,24) g(n) join seed_communities c on c.n = case when g.n % 2 = 0 then 1 else 7 end
join seed_users u on u.n = 2 + (g.n * 3 % 118)
on conflict do nothing;

insert into public.listing_media (listing_id, object_path, mime_type, bytes)
select id, id::text || '/muestra.png', 'image/png', :fixture_image_bytes
from (select md5('poligram:listing:' || n)::uuid id from generate_series(1,3) n) l
on conflict do nothing;

insert into public.conversations (id, kind, title, direct_low, direct_high)
select c.id, case when c.n <= 24 then 'direct'::public.conversation_kind else 'group' end,
  case when c.n > 24 then 'Grupo de estudio ' || c.n end,
  case when c.n <= 24 then least(a.id,b.id) end,
  case when c.n <= 24 then greatest(a.id,b.id) end
from seed_conversations c join seed_users a on a.n = c.n + 1
join seed_users b on b.n = c.n + 2
on conflict do nothing;

insert into public.conversation_members (conversation_id, user_id)
select c.id, u.id from seed_conversations c cross join seed_users u
where u.n in (c.n + 1,c.n + 2) or (c.n > 24 and u.n in (2,4,5))
on conflict do nothing;

insert into public.messages (id, conversation_id, sender_id, body, created_at)
select md5('poligram:message:' || g.n)::uuid, c.id, u.id,
  (array['¿Te viene bien el horario?', 'Puedo llegar después de clase.',
    'Llevaré los materiales que acordamos.', 'Gracias por la actualización.'])[1 + g.n % 4],
  now() - make_interval(mins => 2 * (501 - g.n))
from generate_series(1,500) g(n) join seed_conversations c on c.n = 1 + (g.n - 1) % 32
join seed_users u on u.n = c.n + 1 + ((g.n - 1) / 32) % 2
on conflict do nothing;

insert into public.message_media (message_id, object_path, mime_type, bytes)
select id, id::text || '/muestra.png', 'image/png', :fixture_image_bytes
from (select md5('poligram:message:1')::uuid id) m
on conflict do nothing;
update public.messages set has_image=true where id = md5('poligram:message:1')::uuid;

insert into public.notifications (id, user_id, kind, created_at)
select md5('poligram:notification:' || u.n)::uuid, u.id, 'welcome', now() from seed_users u
where u.n between 2 and 20 on conflict do nothing;
commit;
