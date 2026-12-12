create function private.is_epn_email(value text) returns boolean
language sql immutable set search_path = ''
return coalesce(pg_catalog.lower(pg_catalog.btrim(value)) ~ '^[^@[:space:]]+@epn\.edu\.ec$', false);

create function public.before_user_created(event jsonb) returns jsonb
language sql stable security definer set search_path = ''
return case when private.is_epn_email(event #>> '{user,email}') then '{}'::jsonb
  else '{"error":{"http_code":403,"message":"Utiliza un correo @epn.edu.ec"}}'::jsonb end;
revoke all on function public.before_user_created(jsonb) from public, anon, authenticated;
grant execute on function public.before_user_created(jsonb) to supabase_auth_admin;

create function private.create_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(id) values (new.id);
  insert into public.profile_settings(user_id) values (new.id);
  return new;
end;
$$;
create trigger poligram_auth_user after insert on auth.users
for each row execute function private.create_profile();

create function private.is_verified() returns boolean
language sql stable security definer set search_path = ''
return exists (
  select from auth.users u join public.profiles p on p.id = u.id
  where u.id = auth.uid() and u.email_confirmed_at is not null
  and private.is_epn_email(u.email) and p.status = 'active'
);
create function private.is_active(person uuid) returns boolean
language sql stable security definer set search_path = ''
return exists (select from public.profiles p join auth.users u on u.id = p.id
  where p.id = person and p.status = 'active' and p.onboarding_completed_at is not null
    and u.email_confirmed_at is not null and private.is_epn_email(u.email));
create function private.is_member() returns boolean
language sql stable security definer set search_path = ''
return private.is_active(auth.uid());
create function private.is_blocked(person uuid) returns boolean
language sql stable security definer set search_path = ''
return exists (select from public.user_blocks b
  where (b.blocker_id = auth.uid() and b.blocked_id = person)
     or (b.blocked_id = auth.uid() and b.blocker_id = person));
create function private.is_friend(person uuid) returns boolean
language sql stable security definer set search_path = ''
return exists (select from public.friendships f
  where f.user_low = least(auth.uid(), person) and f.user_high = greatest(auth.uid(), person)
    and f.status = 'accepted');
create function private.can_see_person(person uuid) returns boolean
language sql stable security definer set search_path = ''
return private.is_member() and private.is_active(person) and not private.is_blocked(person);
create function private.can_see_community(target uuid) returns boolean
language sql stable security definer set search_path = ''
return private.is_member() and exists (select from public.communities c where c.id = target
  and (c.visibility = 'institution' or exists (
    select from public.community_members m where m.community_id = c.id and m.user_id = auth.uid())));
create function private.can_see_event(target uuid) returns boolean
language sql stable security definer set search_path = ''
return exists (select from public.events e where e.id = target
  and private.can_see_person(e.organizer_id) and private.can_see_community(e.community_id));
create function private.can_see_post(target uuid) returns boolean
language sql stable security definer set search_path = ''
return exists (select from public.posts p where p.id = target and p.removed_at is null
  and private.can_see_person(p.author_id)
  and (p.event_id is null or private.can_see_event(p.event_id))
  and (p.author_id = auth.uid() or case p.audience
    when 'institution' then true
    when 'friends' then private.is_friend(p.author_id)
    when 'community' then exists (select from public.community_members m
      where m.community_id = p.community_id and m.user_id = auth.uid())
    else false end));
create function private.can_see_listing(target uuid) returns boolean
language sql stable security definer set search_path = ''
return exists (select from public.marketplace_listings l where l.id = target
  and private.can_see_person(l.seller_id) and private.can_see_community(l.community_id)
  and (l.status <> 'withdrawn' or l.seller_id = auth.uid()));
create function private.can_see_conversation(target uuid) returns boolean
language sql stable security definer set search_path = ''
return private.is_member() and exists (select from public.conversations c
  join public.conversation_members m on m.conversation_id = c.id
  where c.id = target and m.user_id = auth.uid()
  and (c.kind = 'group' or (auth.uid() in (c.direct_low, c.direct_high)
    and private.can_see_person(case when c.direct_low = auth.uid() then c.direct_high else c.direct_low end))));
create function private.can_see_message(target uuid) returns boolean
language sql stable security definer set search_path = ''
return exists (select from public.messages m where m.id = target
  and private.can_see_conversation(m.conversation_id) and private.can_see_person(m.sender_id)
  and (m.shared_post_id is null or private.can_see_post(m.shared_post_id))
  and (m.shared_event_id is null or private.can_see_event(m.shared_event_id)));

revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function private.is_verified(), private.is_member(),
  private.can_see_person(uuid), private.can_see_community(uuid), private.can_see_event(uuid),
  private.can_see_post(uuid), private.can_see_listing(uuid), private.can_see_conversation(uuid),
  private.can_see_message(uuid) to authenticated;

do $$
declare relation record;
begin
  for relation in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', relation.tablename);
    execute format('revoke all on public.%I from anon, authenticated', relation.tablename);
  end loop;
end;
$$;
grant select on public.academic_units, public.careers, public.interests, public.profiles,
  public.profile_settings, public.user_interests, public.friendships, public.user_blocks,
  public.communities, public.community_members, public.events, public.event_participants,
  public.event_media, public.posts, public.post_tags, public.post_media, public.comments,
  public.reactions, public.saved_posts, public.polls, public.poll_options, public.poll_votes,
  public.marketplace_listings, public.listing_media, public.conversations,
  public.conversation_members, public.messages, public.message_media, public.notifications,
  public.reports to authenticated;
grant insert (id, conversation_id, sender_id, body, shared_post_id, shared_event_id)
  on public.messages to authenticated;

create policy units_verified on public.academic_units for select to authenticated using ((select private.is_verified()));
create policy careers_verified on public.careers for select to authenticated using ((select private.is_verified()));
create policy interests_verified on public.interests for select to authenticated using ((select private.is_verified()));
create policy profiles_visible on public.profiles for select to authenticated using (
  (id = (select auth.uid()) and (select private.is_verified())) or private.can_see_person(id));
create policy settings_self on public.profile_settings for select to authenticated using (
  user_id = (select auth.uid()) and (select private.is_verified()));
create policy interests_self on public.user_interests for select to authenticated using (
  user_id = (select auth.uid()) and (select private.is_verified()));
create policy friendships_participant on public.friendships for select to authenticated using (
  ((select auth.uid()) = user_low and private.can_see_person(user_high))
  or ((select auth.uid()) = user_high and private.can_see_person(user_low)));
create policy blocks_self on public.user_blocks for select to authenticated using (
  blocker_id = (select auth.uid()) and (select private.is_member()));
create policy communities_visible on public.communities for select to authenticated using (private.can_see_community(id));
create policy membership_visible on public.community_members for select to authenticated using (
  private.can_see_community(community_id) and private.can_see_person(user_id));
create policy events_visible on public.events for select to authenticated using (private.can_see_event(id));
create policy event_participation_visible on public.event_participants for select to authenticated using (
  private.can_see_event(event_id) and private.can_see_person(user_id));
create policy event_media_visible on public.event_media for select to authenticated using (private.can_see_event(event_id));
create policy posts_visible on public.posts for select to authenticated using (private.can_see_post(id));
create policy post_tags_visible on public.post_tags for select to authenticated using (private.can_see_post(post_id));
create policy post_media_visible on public.post_media for select to authenticated using (private.can_see_post(post_id));
create policy comments_visible on public.comments for select to authenticated using (
  private.can_see_post(post_id) and private.can_see_person(author_id) and removed_at is null);
create policy reactions_visible on public.reactions for select to authenticated using (
  private.can_see_post(post_id) and private.can_see_person(user_id));
create policy saved_self on public.saved_posts for select to authenticated using (
  user_id = (select auth.uid()) and private.can_see_post(post_id));
create policy polls_visible on public.polls for select to authenticated using (private.can_see_post(post_id));
create policy poll_options_visible on public.poll_options for select to authenticated using (
  exists (select from public.polls p where p.id = poll_id));
create policy votes_self on public.poll_votes for select to authenticated using (
  user_id = (select auth.uid()) and exists (select from public.polls p where p.id = poll_id));
create policy listings_visible on public.marketplace_listings for select to authenticated using (private.can_see_listing(id));
create policy listing_media_visible on public.listing_media for select to authenticated using (private.can_see_listing(listing_id));
create policy conversations_visible on public.conversations for select to authenticated using (private.can_see_conversation(id));
create policy conversation_members_visible on public.conversation_members for select to authenticated using (
  private.can_see_conversation(conversation_id) and private.can_see_person(user_id));
create policy messages_visible on public.messages for select to authenticated using (private.can_see_message(id));
create policy messages_create on public.messages for insert to authenticated with check (
  sender_id = (select auth.uid()) and private.can_see_conversation(conversation_id)
  and (shared_post_id is null or private.can_see_post(shared_post_id))
  and (shared_event_id is null or private.can_see_event(shared_event_id)));
create policy message_media_visible on public.message_media for select to authenticated using (private.can_see_message(message_id));
create policy notifications_self on public.notifications for select to authenticated using (
  user_id = (select auth.uid()) and (select private.is_member())
  and (actor_id is null or private.can_see_person(actor_id))
  and (post_id is null or private.can_see_post(post_id))
  and (event_id is null or private.can_see_event(event_id))
  and (conversation_id is null or private.can_see_conversation(conversation_id)));
create policy reports_self on public.reports for select to authenticated using (
  reporter_id = (select auth.uid()) and (select private.is_member()));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
select bucket, bucket, false, 5242880, array['image/jpeg','image/png','image/webp']
from unnest(array['avatars','covers','post-media','event-media','marketplace-media','chat-media']) bucket;

create policy media_read on storage.objects for select to authenticated using (
  case bucket_id
    when 'avatars' then exists (select from public.profiles p where p.avatar_path = name)
    when 'covers' then exists (select from public.profiles p where p.cover_path = name)
    when 'post-media' then exists (select from public.post_media m where m.object_path = name)
    when 'event-media' then exists (select from public.event_media m where m.object_path = name)
    when 'marketplace-media' then exists (select from public.listing_media m where m.object_path = name)
    when 'chat-media' then exists (select from public.message_media m where m.object_path = name)
    else false end
);
create policy avatar_upload_self on storage.objects for insert to authenticated with check (
  bucket_id = 'avatars' and (select private.is_member())
  and name ~ ('^' || (select auth.uid())::text || '/[0-9a-f-]{36}\.(jpg|png|webp)$')
);
create policy avatar_delete_unlinked on storage.objects for delete to authenticated using (
  bucket_id = 'avatars' and (select private.is_member())
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and not exists (select from public.profiles p where p.avatar_path = name)
);
alter publication supabase_realtime add table public.messages;
