-- References never copy the article's fields or widen its audience.
create table public.post_listing_refs (
  post_id uuid primary key references public.posts on delete cascade,
  listing_id uuid not null references public.marketplace_listings on delete cascade
);
create index post_listing_refs_listing on public.post_listing_refs(listing_id);
alter table public.post_listing_refs enable row level security;
revoke all on public.post_listing_refs from public, anon, authenticated;
grant select on public.post_listing_refs to authenticated;
create policy post_listing_refs_visible on public.post_listing_refs for select to authenticated
  using (private.can_see_post(post_id) and private.can_see_listing(listing_id));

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
  if draft->>'listing_id' is not null then
    if not private.can_see_listing((draft->>'listing_id')::uuid) or not exists (
      select from public.marketplace_listings l where l.id=(draft->>'listing_id')::uuid
        and l.status in ('available','reserved')
    ) then raise exception 'Artículo no disponible' using errcode='42501'; end if;
    insert into public.post_listing_refs(post_id,listing_id)
      values(target,(draft->>'listing_id')::uuid);
  end if;
  return target;
end $$;


-- Rank at a fixed instant so new posts do not shift later pages.
create or replace function public.feed_page(
  section text default 'recommended', page_offset int default 0,
  page_size int default 20, as_of timestamptz default null, target_post uuid default null
) returns setof jsonb
language sql stable security definer set search_path = '' as $$
  with viewer as (
    select p.id, p.career_id, c.unit_id,
      least(coalesce(as_of, statement_timestamp()), statement_timestamp()) cutoff,
      array(select interest_id from public.user_interests where user_id = p.id) topics
    from public.profiles p join public.careers c on c.id = p.career_id
    where p.id = auth.uid() and private.is_member()
  ), candidates as (
    select p.*, v.cutoff, a.display_name, s.created_at saved_at,
      case when cardinality(v.topics)>0 then private.jaccard(v.topics,
        array(select t.interest_id from public.post_tags t where t.post_id=p.id)) end topic,
      power(0.5::float8, extract(epoch from (v.cutoff-p.published_at))::float8/604800) recency,
      case when private.is_friend(a.id) then 1 when v.career_id=a.career_id then 0.75
        when v.unit_id=c.unit_id then 0.5 else 0 end proximity
    from viewer v cross join public.posts p
    join public.profiles a on a.id=p.author_id join public.careers c on c.id=a.career_id
    left join public.saved_posts s on s.post_id=p.id and s.user_id=v.id
    left join public.events e on e.id=p.event_id
    where p.published_at<=v.cutoff and private.can_see_post(p.id)
      and case when target_post is not null then p.id=target_post
        when section='saved' then s.created_at<=v.cutoff
        else (section='recommended' or (section='friends' and private.is_friend(a.id)))
          and (p.event_id is null or (e.status='scheduled' and e.ends_at>statement_timestamp())) end
  ), page as (
    select x.*, (0.5*coalesce(topic,0)+0.3*recency+0.2*proximity) /
      (case when topic is null then 0.5 else 1 end) score
    from candidates x
    order by case when section='saved' then saved_at end desc, score desc, published_at desc, id
    limit greatest(1,least(coalesce(page_size,20),50)) offset greatest(page_offset,0)
  )
  select jsonb_build_object('id',p.id,'author_id',p.author_id,'author_name',p.display_name,
    'body',p.body,'published_at',p.published_at,'audience',p.audience,'as_of',p.cutoff,
    'event_id',p.event_id,'event',(select jsonb_build_object('title',e.title,'location',e.location,
      'starts_at',e.starts_at,'ends_at',e.ends_at,'status',e.status,'community_id',e.community_id,
      'capacity',e.capacity) from public.events e where e.id=p.event_id),
    'listing',(select jsonb_build_object('id',l.id,'community_id',l.community_id,
      'title',l.title,'price_cents',l.price_cents,'status',l.status)
      from public.post_listing_refs r join public.marketplace_listings l on l.id=r.listing_id
      where r.post_id=p.id and private.can_see_listing(l.id)),
    'photo_path',(select m.object_path from public.post_media m where m.post_id=p.id order by m.id limit 1),
    'tags',array(select i.name from public.post_tags t join public.interests i on i.id=t.interest_id
      where t.post_id=p.id order by i.name))
  from page p order by case when section='saved' then saved_at end desc, p.score desc,p.published_at desc,p.id;
$$;
revoke all on function public.feed_page(text,int,int,timestamptz,uuid) from public, anon;
grant execute on function public.feed_page(text,int,int,timestamptz,uuid) to authenticated;
