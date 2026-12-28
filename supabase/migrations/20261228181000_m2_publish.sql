create function private.write_post(target uuid, draft jsonb) returns void
language plpgsql set search_path = '' as $$
declare
  scope public.audience := (draft->>'audience')::public.audience;
  destination uuid := (draft->>'community_id')::uuid;
  content text := regexp_replace(draft->>'body', '^[[:space:]]+|[[:space:]]+$', '', 'g');
begin
  if not private.is_member() or (scope = 'community' and not exists (
    select from public.community_members where user_id=auth.uid() and community_id=destination
  )) then raise exception 'Acceso denegado' using errcode='42501'; end if;
  if jsonb_typeof(draft->'body') is distinct from 'string' or char_length(content) not between 1 and 5000
    then raise exception 'Contenido inválido'; end if;
  insert into public.posts(id, author_id, audience, community_id, body)
    values(target, auth.uid(), scope, destination, content);
  insert into public.post_tags(post_id,interest_id)
    select distinct target, value::uuid from jsonb_array_elements_text(draft->'tags');
end $$;
revoke all on function private.write_post(uuid,jsonb) from public, anon, authenticated;

create or replace function public.publish_post(draft jsonb) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  target uuid := gen_random_uuid();
begin
  perform private.write_post(target, draft);
  return target;
end $$;
revoke all on function public.publish_post(jsonb) from public, anon;
grant execute on function public.publish_post(jsonb) to authenticated;
