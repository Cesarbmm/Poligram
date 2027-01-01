import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/backend.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../../feed/presentation/providers/feed.dart';
import '../../data/repositories/supabase_communities.dart';
import '../../domain/repositories/community_repository.dart';

const communityPageSize = 20;

final communityViewerId = Provider<String?>(
  (ref) => ref.watch(account.select((a) => a.value?.profile?.id)),
);

final communitiesRevision = Provider((ref) => Object());

final communitiesRepository = Provider<CommunityRepository>(
  (ref) => SupabaseCommunities(ref.watch(backend)),
);

typedef CommunityQuery = ({
  CommunityKind? kind,
  String query,
  bool onlyMine,
  int offset,
});

final communitiesDirectory = FutureProvider.autoDispose
    .family<List<CommunityItem>, CommunityQuery>((ref, key) {
      ref.watch(communityViewerId);
      ref.watch(recommendationRevision);
      ref.watch(communitiesRevision);
      return ref
          .watch(communitiesRepository)
          .listDirectory(
            kind: key.kind,
            query: key.query,
            onlyMine: key.onlyMine,
            offset: key.offset,
            limit: communityPageSize + 1,
          );
    });

final communityDetailsProvider = FutureProvider.autoDispose
    .family<CommunityDetails?, String>((ref, id) {
      ref.watch(communityViewerId);
      ref.watch(recommendationRevision);
      ref.watch(communitiesRevision);
      return ref.watch(communitiesRepository).communityDetails(id);
    });

typedef CommunityMembersKey = ({String communityId, int offset});

final communityMembersProvider = FutureProvider.autoDispose
    .family<List<CommunityMember>, CommunityMembersKey>((ref, key) {
      ref.watch(communityViewerId);
      ref.watch(recommendationRevision);
      ref.watch(communitiesRevision);
      return ref
          .watch(communitiesRepository)
          .listMembers(
            key.communityId,
            offset: key.offset,
            limit: communityPageSize + 1,
          );
    });

final communityEventsPreview = FutureProvider.autoDispose
    .family<List<CommunityEvent>, String>((ref, id) {
      ref.watch(communityViewerId);
      ref.watch(recommendationRevision);
      ref.watch(communitiesRevision);
      return ref
          .watch(communitiesRepository)
          .listEvents(id, from: DateTime.now().toUtc());
    });

final communityListingsPreview = FutureProvider.autoDispose
    .family<List<ListingSummary>, String>((ref, id) {
      ref.watch(communityViewerId);
      ref.watch(recommendationRevision);
      ref.watch(communitiesRevision);
      return ref.watch(communitiesRepository).listMarketplace(id);
    });

class CommunityActions extends Notifier<bool> {
  @override
  bool build() => false;

  void _syncFeedAndCommunities() {
    ref.invalidate(communitiesRevision);
    ref.invalidate(memberships);
    ref.invalidate(feed);
    ref.invalidate(nextPage);
  }

  Future<String?> create(CommunityDraft draft) async {
    if (state || draft.error != null) return null;
    state = true;
    try {
      final id = await ref.read(communitiesRepository).createCommunity(draft);
      if (!ref.mounted) return null;
      _syncFeedAndCommunities();
      return id;
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<bool> update(
    String communityId, {
    required String name,
    required String description,
    required CommunityVisibility visibility,
  }) async {
    if (state || CommunityDraft.validateMeta(name, description) != null) {
      return false;
    }
    state = true;
    try {
      await ref
          .read(communitiesRepository)
          .updateCommunity(
            communityId,
            name: name,
            description: description,
            visibility: visibility,
          );
      if (!ref.mounted) return false;
      _syncFeedAndCommunities();
      return true;
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<bool> join(String communityId) async {
    if (state) return false;
    state = true;
    try {
      await ref.read(communitiesRepository).joinCommunity(communityId);
      if (!ref.mounted) return false;
      _syncFeedAndCommunities();
      return true;
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<bool> leave(String communityId) async {
    if (state) return false;
    state = true;
    try {
      await ref.read(communitiesRepository).leaveCommunity(communityId);
      if (!ref.mounted) return false;
      _syncFeedAndCommunities();
      return true;
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<bool> changeRole(
    String communityId,
    String memberId,
    MembershipRole role,
  ) async {
    if (state) return false;
    state = true;
    try {
      await ref
          .read(communitiesRepository)
          .changeRole(communityId, memberId, role);
      if (!ref.mounted) return false;
      ref.invalidate(communitiesRevision);
      return true;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final communityActions = NotifierProvider.autoDispose<CommunityActions, bool>(
  CommunityActions.new,
);
