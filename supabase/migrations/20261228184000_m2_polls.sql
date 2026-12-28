create function private.add_poll(target uuid,draft jsonb) returns void
language plpgsql set search_path = '' as $$
declare
  poll uuid;
  labels text[];
  hours int := (draft->>'hours')::int;
begin
  if hours is null or hours not in (24,72,168)
     or jsonb_typeof(draft->'options') is distinct from 'array'
     or exists(select from jsonb_array_elements(draft->'options') x where jsonb_typeof(x) <> 'string')
  then raise exception 'Encuesta inválida'; end if;
  select array_agg(regexp_replace(value,'^[[:space:]]+|[[:space:]]+$','','g') order by ord)
    into labels from jsonb_array_elements_text(draft->'options') with ordinality as x(value,ord);
  if coalesce(cardinality(labels),0) not between 2 and 6
     or exists(select from unnest(labels) label where char_length(label) not between 1 and 100)
     or (select count(distinct lower(label)) from unnest(labels) label) <> cardinality(labels)
  then raise exception 'Opciones inválidas'; end if;
  insert into public.polls(post_id,question,closes_at)
    select id,body,clock_timestamp()+make_interval(hours=>hours) from public.posts where id=target
    returning id into poll;
  insert into public.poll_options(poll_id,label,position)
    select poll,label,(ord-1)::smallint from unnest(labels) with ordinality as x(label,ord);
end $$;
revoke all on function private.add_poll(uuid,jsonb) from public,anon,authenticated;

create or replace function public.publish_post(draft jsonb) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  target uuid := coalesce(split_part(draft->>'photo','/',1)::uuid,gen_random_uuid());
begin
  perform private.write_post(target, draft);
  if draft->>'photo' is not null then perform private.link_photo(target,draft->>'photo'); end if;
  if draft->'poll' is not null and draft->'poll' <> 'null'::jsonb then
    perform private.add_poll(target,draft->'poll');
  end if;
  return target;
end $$;

create function public.poll_results(target_id uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('question',p.question,'closes_at',p.closes_at,
    'closed',p.closes_at is not null and p.closes_at<=statement_timestamp(),
    'mine',(select v.option_id from public.poll_votes v where v.poll_id=p.id and v.user_id=auth.uid()),
    'options',(select jsonb_agg(jsonb_build_object('id',o.id,'label',o.label,'votes',
      (select count(*) from public.poll_votes v where v.poll_id=p.id and v.option_id=o.id
        and private.can_see_person(v.user_id))) order by o.position)
      from public.poll_options o where o.poll_id=p.id))
  from public.polls p where p.post_id=target_id and private.can_see_post(target_id);
$$;
revoke all on function public.poll_results(uuid) from public,anon;
grant execute on function public.poll_results(uuid) to authenticated;

create function public.vote_post_poll(target_id uuid, option_value uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  poll public.polls%rowtype;
begin
  select * into poll from public.polls p where p.post_id=target_id for update;
  if not found or not private.can_see_post(target_id) then
    raise exception 'Encuesta no disponible' using errcode='42501';
  end if;
  if poll.closes_at is not null and clock_timestamp()>=poll.closes_at then
    raise exception 'Encuesta cerrada';
  end if;
  if not exists(select from public.poll_options o where o.poll_id=poll.id and o.id=option_value) then
    raise exception 'Opción inválida';
  end if;
  insert into public.poll_votes(poll_id,user_id,option_id) values(poll.id,auth.uid(),option_value)
    on conflict(poll_id,user_id) do nothing;
  if not found and not exists(select from public.poll_votes where poll_id=poll.id
      and user_id=auth.uid() and option_id=option_value) then
    raise exception 'Ya votaste';
  end if;
  return true;
end $$;
revoke all on function public.vote_post_poll(uuid,uuid) from public,anon;
grant execute on function public.vote_post_poll(uuid,uuid) to authenticated;

create or replace function public.post_activity(target_id uuid) returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'comments',(select count(*) from public.comments where post_id=target_id),
    'reactions',(select count(*) from public.reactions where post_id=target_id),
    'mine',(select kind from public.reactions where post_id=target_id and user_id=auth.uid()),
    'saved',exists(select from public.saved_posts where post_id=target_id and user_id=auth.uid())
  ) || case when p.result is null then '{}'::jsonb else jsonb_build_object('poll',p.result) end
  from public.posts cross join lateral (select public.poll_results(target_id) result) p where id=target_id;
$$;
