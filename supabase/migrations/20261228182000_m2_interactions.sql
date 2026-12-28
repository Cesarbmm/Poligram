-- RLS filters inaccessible authors, removed comments and private bookmarks.
create function public.post_activity(target_id uuid) returns jsonb
language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'comments',(select count(*) from public.comments where post_id=target_id),
    'reactions',(select count(*) from public.reactions where post_id=target_id),
    'mine',(select kind from public.reactions where post_id=target_id and user_id=auth.uid()),
    'saved',exists(select from public.saved_posts where post_id=target_id and user_id=auth.uid())
  ) from public.posts where id=target_id;
$$;

create function public.interact_post(target_id uuid, action text, value text) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  if not private.can_see_post(target_id) then
    raise exception 'Publicación no disponible' using errcode='42501';
  end if;
  case action
    when 'comment' then
      insert into public.comments(post_id,author_id,body)
      values(target_id,auth.uid(),regexp_replace(value,'^[[:space:]]+|[[:space:]]+$','','g'));
    when 'reaction' then
      if value='' then
        delete from public.reactions where post_id=target_id and user_id=auth.uid();
      else
        insert into public.reactions(post_id,user_id,kind) values(target_id,auth.uid(),value)
          on conflict(post_id,user_id) do update set kind=excluded.kind;
      end if;
    when 'save' then
      if value='true' then
        insert into public.saved_posts(user_id,post_id) values(auth.uid(),target_id) on conflict do nothing;
      elsif value='false' then
        delete from public.saved_posts where user_id=auth.uid() and post_id=target_id;
      else raise exception 'Valor inválido'; end if;
    else raise exception 'Acción inválida';
  end case;
  return true;
end $$;
revoke all on function public.post_activity(uuid), public.interact_post(uuid,text,text) from public, anon;
grant execute on function public.post_activity(uuid), public.interact_post(uuid,text,text) to authenticated;
