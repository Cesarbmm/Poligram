import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/community_repository.dart';

typedef _Row = Map<String, dynamic>;

class SupabaseCommunities implements CommunityRepository {
  SupabaseCommunities(this.client);
  final SupabaseClient client;

  CommunityItem _itemFromRow(_Row row) => (
    id: row['id'] as String,
    slug: row['slug'] as String,
    name: row['name'] as String,
    description: (row['description'] as String?) ?? '',
    kind: CommunityKind.values.byName(row['kind'] as String),
    visibility: CommunityVisibility.values.byName(row['visibility'] as String),
    viewerRole: row['viewer_role'] == null
        ? null
        : MembershipRole.values.byName(row['viewer_role'] as String),
    memberCount: (row['member_count'] as num).toInt(),
    upcomingEventsCount: (row['upcoming_events_count'] as num).toInt(),
    activeListingsCount: (row['active_listings_count'] as num).toInt(),
  );

  @override
  Future<List<CommunitySummary>> listCommunities({CommunityKind? kind}) async {
    final items = await listDirectory(kind: kind, limit: 50);
    return [
      for (final item in items)
        (
          id: item.id,
          name: item.name,
          kind: item.kind,
          viewerRole: item.viewerRole,
        ),
    ];
  }

  @override
  Future<List<CommunityItem>> listDirectory({
    CommunityKind? kind,
    String query = '',
    bool onlyMine = false,
    int offset = 0,
    int limit = 20,
  }) async {
    final dynamic data = await client.rpc(
      'list_communities',
      params: {
        'kind_value': kind?.name,
        'query_text': query.trim(),
        'only_mine': onlyMine,
        'page_size': limit,
        'page_offset': offset,
      },
    );
    return (data as List).cast<_Row>().map(_itemFromRow).toList();
  }

  @override
  Future<CommunityDetails?> communityDetails(String communityId) async {
    final row = await client.rpc<_Row?>(
      'community_details',
      params: {'target_id': communityId},
    );
    if (row == null) return null;
    return CommunityDetails(
      community: _itemFromRow(row),
      createdAt: DateTime.parse(row['created_at'] as String).toUtc(),
      ownerId: row['owner_id'] as String?,
      ownerName: row['owner_name'] as String?,
    );
  }

  @override
  Future<List<CommunityMember>> listMembers(
    String communityId, {
    int offset = 0,
    int limit = 20,
  }) async {
    final dynamic data = await client.rpc(
      'community_members_page',
      params: {
        'target_id': communityId,
        'page_size': limit,
        'page_offset': offset,
      },
    );
    return (data as List).cast<_Row>().map((row) {
      return (
        userId: row['user_id'] as String,
        displayName: (row['display_name'] as String?) ?? 'Estudiante',
        nickname: (row['nickname'] as String?) ?? '',
        avatarPath: row['avatar_path'] as String?,
        role: MembershipRole.values.byName(row['role'] as String),
        joinedAt: DateTime.parse(row['joined_at'] as String).toUtc(),
      );
    }).toList();
  }

  @override
  Future<String> createCommunity(CommunityDraft draft) async {
    if (draft.error != null) throw ArgumentError(draft.error);
    return client.rpc<String>(
      'create_community',
      params: {
        'name_value': draft.name.trim(),
        'description_value': draft.description.trim(),
        'kind_value': draft.kind.name,
        'visibility_value': draft.visibility.name,
      },
    );
  }

  @override
  Future<void> updateCommunity(
    String communityId, {
    required String name,
    required String description,
    required CommunityVisibility visibility,
  }) async {
    final error = CommunityDraft.validateMeta(name, description);
    if (error != null) throw ArgumentError(error);
    await client.rpc(
      'update_community',
      params: {
        'target_id': communityId,
        'name_value': name.trim(),
        'description_value': description.trim(),
        'visibility_value': visibility.name,
      },
    );
  }

  @override
  Future<void> joinCommunity(String communityId) async {
    await client.rpc(
      'join_community',
      params: {'community_value': communityId},
    );
  }

  @override
  Future<void> leaveCommunity(String communityId) async {
    await client.rpc(
      'leave_community',
      params: {'community_value': communityId},
    );
  }

  @override
  Future<void> changeRole(
    String communityId,
    String memberId,
    MembershipRole role,
  ) async {
    await client.rpc(
      'change_member_role',
      params: {
        'community_value': communityId,
        'member_value': memberId,
        'role_value': role.name,
      },
    );
  }

  @override
  Future<List<CommunityEvent>> listEvents(
    String communityId, {
    DateTime? from,
  }) async {
    var query = client
        .from('events')
        .select(
          'id, community_id, title, location, starts_at, ends_at, status, capacity',
        )
        .eq('community_id', communityId);
    if (from != null) {
      query = query.gte('ends_at', from.toUtc().toIso8601String());
    }
    final rows = await query.order('starts_at', ascending: true).limit(20);
    return rows.map((row) {
      return (
        id: row['id'] as String,
        communityId: row['community_id'] as String,
        title: row['title'] as String,
        location: row['location'] as String,
        startsAt: DateTime.parse(row['starts_at'] as String).toUtc(),
        endsAt: DateTime.parse(row['ends_at'] as String).toUtc(),
        status: EventStatus.values.byName(row['status'] as String),
        capacity: row['capacity'] as int?,
      );
    }).toList();
  }

  @override
  Future<void> reserveEvent(String eventId) async {
    await client.rpc('reserve_event', params: {'target_id': eventId});
  }

  @override
  Future<List<ListingSummary>> listMarketplace(String communityId) async {
    final rows = await client
        .from('marketplace_listings')
        .select('id, community_id, title, price_cents, status')
        .eq('community_id', communityId)
        .inFilter('status', const ['available', 'reserved'])
        .order('created_at', ascending: false)
        .limit(20);
    return rows.map((row) {
      return (
        id: row['id'] as String,
        communityId: row['community_id'] as String,
        title: row['title'] as String,
        priceCents: (row['price_cents'] as num).toInt(),
        status: ListingStatus.values.byName(row['status'] as String),
      );
    }).toList();
  }
}
