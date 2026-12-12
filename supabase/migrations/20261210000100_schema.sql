create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create type public.account_status as enum ('active', 'suspended');
create type public.friend_status as enum ('pending', 'accepted', 'rejected');
create type public.audience as enum ('institution', 'friends', 'self', 'community');
create type public.community_kind as enum ('marketplace', 'sports', 'academic', 'culture', 'reading');
create type public.community_role as enum ('owner', 'moderator', 'member');
create type public.community_visibility as enum ('institution', 'members');
create type public.event_status as enum ('scheduled', 'cancelled', 'completed');
create type public.listing_status as enum ('available', 'reserved', 'sold', 'withdrawn');
create type public.conversation_kind as enum ('direct', 'group');
create type public.report_status as enum ('open', 'reviewing', 'resolved', 'dismissed');
create type public.interest_category as enum ('academic', 'sports', 'culture', 'hobbies', 'campus');

create table public.academic_units (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,
  name text unique not null
);
create table public.careers (
  id uuid primary key default gen_random_uuid(),
  unit_id uuid not null references public.academic_units,
  code text unique not null,
  name text not null,
  modality text not null check (modality in ('presential', 'dual')),
  admission_2026_b boolean not null,
  unique (unit_id, name)
);
create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  display_name text check (char_length(trim(display_name)) between 2 and 80),
  nickname text unique check (nickname ~ '^[a-z0-9_]{3,24}$'),
  career_id uuid references public.careers,
  semester smallint check (semester between 1 and 12),
  avatar_path text unique check (avatar_path like id::text || '/%'),
  cover_path text unique check (cover_path like id::text || '/%'),
  status public.account_status not null default 'active',
  onboarding_completed_at timestamptz,
  created_at timestamptz not null default now(),
  check (onboarding_completed_at is null or
    (display_name is not null and nickname is not null and career_id is not null and semester is not null))
);
create index profiles_nickname_search on public.profiles (nickname text_pattern_ops);
create index profiles_career on public.profiles (career_id);
create table public.profile_settings (
  user_id uuid primary key references public.profiles on delete cascade,
  discoverable boolean not null default true
);
create table public.interests (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  name text not null,
  category public.interest_category not null,
  unique (category, name)
);
create table public.user_interests (
  user_id uuid references public.profiles on delete cascade,
  interest_id uuid references public.interests on delete cascade,
  primary key (user_id, interest_id)
);
create table public.friendships (
  user_low uuid references public.profiles on delete cascade,
  user_high uuid references public.profiles on delete cascade,
  requested_by uuid not null references public.profiles on delete cascade,
  status public.friend_status not null default 'pending',
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  primary key (user_low, user_high),
  check (user_low < user_high),
  check (requested_by in (user_low, user_high)),
  check ((status = 'pending') = (responded_at is null))
);
create index friendships_reverse on public.friendships (user_high, status);
create table public.user_blocks (
  blocker_id uuid references public.profiles on delete cascade,
  blocked_id uuid references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
create index user_blocks_reverse on public.user_blocks (blocked_id, blocker_id);

create table public.communities (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles,
  slug text unique not null,
  name text not null,
  description text not null default '',
  kind public.community_kind not null,
  visibility public.community_visibility not null default 'institution',
  created_at timestamptz not null default now()
);
create table public.community_members (
  community_id uuid references public.communities on delete cascade,
  user_id uuid references public.profiles on delete cascade,
  role public.community_role not null default 'member',
  joined_at timestamptz not null default now(),
  primary key (community_id, user_id)
);
create unique index community_one_owner on public.community_members (community_id) where role = 'owner';
create index community_members_by_user on public.community_members (user_id, community_id);
create table public.events (
  id uuid primary key default gen_random_uuid(),
  community_id uuid not null references public.communities,
  organizer_id uuid not null references public.profiles,
  title text not null,
  description text not null default '',
  location text not null,
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  capacity integer check (capacity > 0),
  status public.event_status not null default 'scheduled',
  created_at timestamptz not null default now()
);
create index events_community_start on public.events (community_id, starts_at);
create table public.event_participants (
  event_id uuid references public.events on delete cascade,
  user_id uuid references public.profiles on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (event_id, user_id)
);
create table public.event_media (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events on delete cascade,
  object_path text unique not null check (object_path like event_id::text || '/%'),
  mime_type text not null check (mime_type in ('image/jpeg', 'image/png', 'image/webp')),
  bytes integer not null check (bytes between 1 and 5242880)
);
create table public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles,
  community_id uuid references public.communities,
  event_id uuid unique references public.events,
  audience public.audience not null default 'institution',
  body text not null check (char_length(trim(body)) between 1 and 5000),
  published_at timestamptz not null default now(),
  removed_at timestamptz,
  check ((audience = 'community') = (community_id is not null))
);
create index posts_recent on public.posts (published_at desc, id) where removed_at is null;
create index posts_author on public.posts (author_id, published_at desc);
create index posts_community on public.posts (community_id);
create table public.post_tags (
  post_id uuid references public.posts on delete cascade,
  interest_id uuid references public.interests on delete cascade,
  primary key (post_id, interest_id)
);
create table public.post_media (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts on delete cascade,
  object_path text unique not null check (object_path like post_id::text || '/%'),
  mime_type text not null check (mime_type in ('image/jpeg', 'image/png', 'image/webp')),
  bytes integer not null check (bytes between 1 and 5242880)
);
create index post_media_post on public.post_media (post_id);
create table public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts on delete cascade,
  author_id uuid not null references public.profiles,
  body text not null check (char_length(trim(body)) between 1 and 2000),
  created_at timestamptz not null default now(),
  removed_at timestamptz
);
create index comments_post on public.comments (post_id, created_at);
create table public.reactions (
  post_id uuid references public.posts on delete cascade,
  user_id uuid references public.profiles on delete cascade,
  kind text not null check (kind in ('like', 'celebrate', 'support')),
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
create table public.saved_posts (
  user_id uuid references public.profiles on delete cascade,
  post_id uuid references public.posts on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);
create table public.polls (
  id uuid primary key default gen_random_uuid(),
  post_id uuid unique not null references public.posts on delete cascade,
  question text not null,
  closes_at timestamptz
);
create table public.poll_options (
  id uuid primary key default gen_random_uuid(),
  poll_id uuid not null references public.polls on delete cascade,
  label text not null,
  position smallint not null check (position >= 0),
  unique (poll_id, position),
  unique (poll_id, id)
);
create table public.poll_votes (
  poll_id uuid,
  user_id uuid references public.profiles on delete cascade,
  option_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (poll_id, user_id),
  foreign key (poll_id, option_id) references public.poll_options (poll_id, id) on delete cascade
);
create table public.marketplace_listings (
  id uuid primary key default gen_random_uuid(),
  community_id uuid not null references public.communities,
  seller_id uuid not null references public.profiles,
  title text not null,
  description text not null,
  price_cents integer not null check (price_cents >= 0),
  currency char(3) not null default 'USD' check (currency = 'USD'),
  status public.listing_status not null default 'available',
  created_at timestamptz not null default now()
);
create index listings_community_status on public.marketplace_listings (community_id, status);
create table public.listing_media (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.marketplace_listings on delete cascade,
  object_path text unique not null check (object_path like listing_id::text || '/%'),
  mime_type text not null check (mime_type in ('image/jpeg', 'image/png', 'image/webp')),
  bytes integer not null check (bytes between 1 and 5242880)
);
create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  kind public.conversation_kind not null,
  title text,
  direct_low uuid references public.profiles,
  direct_high uuid references public.profiles,
  created_at timestamptz not null default now(),
  unique (direct_low, direct_high),
  check ((kind = 'direct' and direct_low is not null and direct_high is not null and direct_low < direct_high)
    or (kind = 'group' and direct_low is null and direct_high is null and title is not null))
);
create table public.conversation_members (
  conversation_id uuid references public.conversations on delete cascade,
  user_id uuid references public.profiles on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);
create index conversation_members_user on public.conversation_members (user_id, conversation_id);
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null,
  sender_id uuid not null,
  body text check (char_length(trim(body)) between 1 and 4000),
  shared_post_id uuid references public.posts,
  shared_event_id uuid references public.events,
  has_image boolean not null default false,
  created_at timestamptz not null default now(),
  foreign key (conversation_id, sender_id)
    references public.conversation_members on delete cascade,
  check (num_nonnulls(shared_post_id, shared_event_id) <= 1),
  check (body is not null or has_image or num_nonnulls(shared_post_id, shared_event_id) = 1)
);
create index messages_conversation_time on public.messages (conversation_id, created_at desc, id);
create table public.message_media (
  message_id uuid primary key references public.messages on delete cascade,
  object_path text unique not null check (object_path like message_id::text || '/%'),
  mime_type text not null check (mime_type in ('image/jpeg', 'image/png', 'image/webp')),
  bytes integer not null check (bytes between 1 and 5242880)
);
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  actor_id uuid references public.profiles on delete set null,
  kind text not null,
  post_id uuid references public.posts on delete cascade,
  event_id uuid references public.events on delete cascade,
  conversation_id uuid references public.conversations on delete cascade,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  check (num_nonnulls(post_id, event_id, conversation_id) <= 1)
);
create index notifications_user_time on public.notifications (user_id, created_at desc);
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles,
  reported_user_id uuid references public.profiles,
  post_id uuid references public.posts,
  comment_id uuid references public.comments,
  community_id uuid references public.communities,
  event_id uuid references public.events,
  listing_id uuid references public.marketplace_listings,
  message_id uuid references public.messages,
  reason text not null,
  status public.report_status not null default 'open',
  created_at timestamptz not null default now(),
  check (num_nonnulls(reported_user_id, post_id, comment_id, community_id, event_id, listing_id, message_id) = 1)
);
create table public.moderation_actions (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null references public.reports,
  moderator_id uuid not null references public.profiles,
  action text not null check (action in ('dismiss', 'warn', 'remove_content', 'suspend', 'reinstate')),
  reason text not null,
  created_at timestamptz not null default now()
);
