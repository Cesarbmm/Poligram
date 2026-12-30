-- Rank at a fixed instant so new posts do not shift later pages.
create function public.feed_page(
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
    'photo_path',(select m.object_path from public.post_media m where m.post_id=p.id order by m.id limit 1),
    'tags',array(select i.name from public.post_tags t join public.interests i on i.id=t.interest_id
      where t.post_id=p.id order by i.name))
  from page p order by case when section='saved' then saved_at end desc, p.score desc,p.published_at desc,p.id;
$$;
revoke all on function public.feed_page(text,int,int,timestamptz,uuid) from public, anon;
grant execute on function public.feed_page(text,int,int,timestamptz,uuid) to authenticated;
