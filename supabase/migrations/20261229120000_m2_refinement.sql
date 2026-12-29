-- Expand reactions without deleting or reinterpreting legacy records.
alter table public.reactions drop constraint reactions_kind_check;
alter table public.reactions add constraint reactions_kind_check check (
  kind in ('like','love','funny','wow','sad','angry','celebrate','support')
);

create or replace function public.post_activity(target_id uuid) returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'comments',(select count(*) from public.comments where post_id=target_id),
    'reactions',(select count(*) from public.reactions where post_id=target_id),
    'reaction_counts',coalesce((select jsonb_object_agg(r.kind,r.total)
      from (select kind,count(*) total from public.reactions
            where post_id=target_id group by kind) r),'{}'::jsonb),
    'mine',(select kind from public.reactions where post_id=target_id and user_id=auth.uid()),
    'saved',exists(select from public.saved_posts where post_id=target_id and user_id=auth.uid())
  ) || case when p.result is null then '{}'::jsonb else jsonb_build_object('poll',p.result) end
  from public.posts cross join lateral (select public.poll_results(target_id) result) p where id=target_id;
$$;

-- A question is independent of the editable post caption. Older clients remain supported.
create or replace function private.add_poll(target uuid,draft jsonb) returns void
language plpgsql set search_path = '' as $$
declare
  poll_id_value uuid;
  labels text[];
  hours int := (draft->>'hours')::int;
  question_text text;
begin
  if draft ? 'question' then
    if jsonb_typeof(draft->'question') is distinct from 'string' then
      raise exception 'Pregunta inválida';
    end if;
    question_text := regexp_replace(draft->>'question','^[[:space:]]+|[[:space:]]+$','','g');
    if char_length(question_text) not between 1 and 300 then raise exception 'Pregunta inválida'; end if;
  else
    select body into question_text from public.posts where id=target;
  end if;
  if hours is null or hours not in (24,72,168)
     or jsonb_typeof(draft->'options') is distinct from 'array' then
    raise exception 'Encuesta inválida';
  end if;
  if exists(select from jsonb_array_elements(draft->'options') as x(item) where jsonb_typeof(x.item) <> 'string')
    then raise exception 'Opciones inválidas'; end if;
  select array_agg(regexp_replace(value,'^[[:space:]]+|[[:space:]]+$','','g') order by ord)
    into labels from jsonb_array_elements_text(draft->'options') with ordinality as x(value,ord);
  if coalesce(cardinality(labels),0) not between 2 and 6
     or exists(select from unnest(labels) label where char_length(label) not between 1 and 100)
     or (select count(distinct lower(label)) from unnest(labels) label) <> cardinality(labels)
  then raise exception 'Opciones inválidas'; end if;
  insert into public.polls(post_id,question,closes_at)
    values(target,question_text,clock_timestamp()+make_interval(hours=>hours))
    returning id into poll_id_value;
  insert into public.poll_options(poll_id,label,position)
    select poll_id_value,label,(ord-1)::smallint from unnest(labels) with ordinality as x(label,ord);
end $$;
revoke all on function private.add_poll(uuid,jsonb) from public,anon,authenticated;

-- Editing changes only the announcement/caption, not the audience, attachments or votes.
create function public.edit_post(target_id uuid, body_value text) returns void
language plpgsql security definer set search_path = '' as $$
declare content text := regexp_replace(body_value,'^[[:space:]]+|[[:space:]]+$','','g');
begin
  if not private.is_member() or not private.can_see_post(target_id) then
    raise exception 'Publicación no disponible' using errcode='42501';
  end if;
  if content is null or char_length(content) not between 1 and 5000 then
    raise exception 'Contenido inválido' using errcode='22023';
  end if;
  update public.posts set body=content
    where id=target_id and author_id=auth.uid() and removed_at is null;
  if not found then raise exception 'Solo el autor puede editar' using errcode='42501'; end if;
end $$;
revoke all on function public.edit_post(uuid,text) from public,anon,authenticated;
grant execute on function public.edit_post(uuid,text) to authenticated;

-- One canonical community event and one announcement in the same transaction.
-- A public community publishes to the institution; a private community never expands its visibility.
create function public.publish_community_event(
  community_value uuid, title_value text, description_value text, location_value text,
  starts_value timestamptz, ends_value timestamptz
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  target uuid;
  scope public.audience;
  title_text text := regexp_replace(title_value,'^[[:space:]]+|[[:space:]]+$','','g');
  description_text text := regexp_replace(description_value,'^[[:space:]]+|[[:space:]]+$','','g');
  location_text text := regexp_replace(location_value,'^[[:space:]]+|[[:space:]]+$','','g');
begin
  if not private.is_member() then raise exception 'Acceso denegado' using errcode='42501'; end if;
  select case when c.visibility='institution' then 'institution'::public.audience else 'community'::public.audience end
    into scope from public.communities c join public.community_members m on m.community_id=c.id
    where c.id=community_value and m.user_id=auth.uid();
  if not found then raise exception 'Selecciona una comunidad a la que pertenezcas' using errcode='42501'; end if;
  if title_text is null or char_length(title_text) not between 1 and 120
     or description_text is null or char_length(description_text) not between 1 and 5000
     or location_text is null or char_length(location_text) not between 1 and 200
     or starts_value is null or ends_value is null or starts_value<=statement_timestamp()
     or ends_value<=starts_value or not isfinite(starts_value) or not isfinite(ends_value)
    then raise exception 'Datos del evento inválidos' using errcode='22023'; end if;
  insert into public.events(community_id,organizer_id,title,description,location,starts_at,ends_at)
    values(community_value,auth.uid(),title_text,description_text,location_text,starts_value,ends_value)
    returning id into target;
  insert into public.posts(author_id,community_id,event_id,audience,body)
    values(auth.uid(),case when scope='community' then community_value end,target,scope,description_text);
  return target;
end $$;
revoke all on function public.publish_community_event(uuid,text,text,text,timestamptz,timestamptz) from public,anon,authenticated;
grant execute on function public.publish_community_event(uuid,text,text,text,timestamptz,timestamptz) to authenticated;

-- RLS on the underlying entities applies to both the event and its visible participants.
create function public.event_details(target_id uuid) returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object('id',e.id,'community_id',e.community_id,'title',e.title,
    'description',e.description,'location',e.location,'starts_at',e.starts_at,'ends_at',e.ends_at,
    'status',e.status,'capacity',e.capacity,'organizer',p.display_name,
    'community',c.name,
    'participants',(select count(*) from public.event_participants where event_id=e.id),
    'joined',exists(select from public.event_participants where event_id=e.id and user_id=auth.uid()),
    'post_id',(select id from public.posts where event_id=e.id))
  from public.events e join public.profiles p on p.id=e.organizer_id
    join public.communities c on c.id=e.community_id where e.id=target_id;
$$;
revoke all on function public.event_details(uuid) from public,anon,authenticated;
grant execute on function public.event_details(uuid) to authenticated;
