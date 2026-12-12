enum CommunityKind { marketplace, sports, academic, culture, reading }

enum MembershipRole { owner, moderator, member }

enum EventStatus { scheduled, completed, cancelled }

enum ListingStatus { available, reserved, sold, withdrawn }

typedef CommunitySummary = ({
  String id,
  String name,
  CommunityKind kind,
  MembershipRole? viewerRole,
});

typedef CommunityEvent = ({
  String id,
  String communityId,
  String title,
  String location,
  DateTime startsAt,
  DateTime endsAt,
  EventStatus status,
  int? capacity,
});

typedef ListingSummary = ({
  String id,
  String communityId,
  String title,
  int priceCents,
  ListingStatus status,
});

abstract interface class CommunityRepository {
  Future<List<CommunitySummary>> listCommunities({CommunityKind? kind});
  Future<void> joinCommunity(String communityId);
  Future<void> changeRole(
    String communityId,
    String memberId,
    MembershipRole role,
  );
  Future<List<CommunityEvent>> listEvents(String communityId, {DateTime? from});
  Future<void> reserveEvent(String eventId);
  Future<List<ListingSummary>> listMarketplace(String communityId);
}
