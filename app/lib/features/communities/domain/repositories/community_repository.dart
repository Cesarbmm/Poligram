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

class EventDraft {
  const EventDraft({
    required this.communityId,
    required this.title,
    required this.description,
    required this.location,
    required this.startsAt,
    required this.endsAt,
  });
  final String? communityId;
  final String title, description, location;
  final DateTime startsAt, endsAt;
  String? get error {
    if (communityId == null) return 'Selecciona una comunidad.';
    if (title.trim().isEmpty || title.trim().runes.length > 120) {
      return 'Escribe un título de hasta 120 caracteres.';
    }
    if (description.trim().isEmpty || description.trim().runes.length > 5000) {
      return 'Escribe una descripción de hasta 5000 caracteres.';
    }
    if (location.trim().isEmpty || location.trim().runes.length > 200) {
      return 'Indica un lugar de hasta 200 caracteres.';
    }
    if (!startsAt.isAfter(DateTime.now()) || !endsAt.isAfter(startsAt)) {
      return 'Selecciona una fecha futura y una hora de fin posterior al inicio.';
    }
    return null;
  }
}

class EventDetails {
  const EventDetails({
    required this.event,
    required this.description,
    required this.community,
    required this.organizer,
    required this.participants,
    required this.joined,
    this.postId,
  });
  final CommunityEvent event;
  final String description, community, organizer;
  final int participants;
  final bool joined;
  final String? postId;
}

// Specialized event operations used by Crear and Feed; reuse in M4.
abstract interface class CommunityEventsRepository {
  Future<String> publish(EventDraft draft);
  Future<EventDetails?> findEvent(String id);
  Future<void> reserveEvent(String id);
}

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
