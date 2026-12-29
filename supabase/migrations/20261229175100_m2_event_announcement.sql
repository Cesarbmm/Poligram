-- A public event announcement must retain the community to satisfy the
-- composite event foreign key. The exception is strictly for linked events;
-- the original audience rule remains unchanged for ordinary posts.
do $$
declare original_constraint name;
begin
  select c.conname into strict original_constraint
  from pg_catalog.pg_constraint c
  where c.conrelid = 'public.posts'::regclass and c.contype = 'c'
    and cardinality(c.conkey) = 2
    and c.conkey @> array[
      (select attnum from pg_catalog.pg_attribute
       where attrelid = c.conrelid and attname = 'audience'),
      (select attnum from pg_catalog.pg_attribute
       where attrelid = c.conrelid and attname = 'community_id')
    ];
  execute format('alter table public.posts drop constraint %I', original_constraint);
end $$;

alter table public.posts add constraint posts_audience_community_check check (
  ((audience = 'community') = (community_id is not null))
  or (audience = 'institution' and event_id is not null and community_id is not null)
);

-- The existing event/community FK, event visibility rule, and RLS remain in force.
create or replace function public.publish_community_event(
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
    values(auth.uid(),community_value,target,scope,description_text);
  return target;
end $$;
revoke all on function public.publish_community_event(uuid,text,text,text,timestamptz,timestamptz) from public,anon,authenticated;
grant execute on function public.publish_community_event(uuid,text,text,text,timestamptz,timestamptz) to authenticated;

