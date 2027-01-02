enum CommunityKind { marketplace, sports, academic, culture, reading }

enum CommunityVisibility { institution, members }

enum MembershipRole { owner, moderator, member }

enum EventStatus { scheduled, completed, cancelled }

enum ListingStatus { available, reserved, sold, withdrawn }

typedef CommunitySummary = ({
  String id,
  String name,
  CommunityKind kind,
  MembershipRole? viewerRole,
});

typedef CommunityItem = ({
  String id,
  String slug,
  String name,
  String description,
  CommunityKind kind,
  CommunityVisibility visibility,
  MembershipRole? viewerRole,
  int memberCount,
  int upcomingEventsCount,
  int activeListingsCount,
});

typedef CommunityMember = ({
  String userId,
  String displayName,
  String nickname,
  String? avatarPath,
  MembershipRole role,
  DateTime joinedAt,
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

class CommunityDraft {
  const CommunityDraft({
    required this.name,
    required this.description,
    required this.kind,
    required this.visibility,
  });

  final String name;
  final String description;
  final CommunityKind kind;
  final CommunityVisibility visibility;

  static String? validateMeta(String name, String description) {
    final trimmedName = name.trim();
    if (trimmedName.runes.length < 3 || trimmedName.runes.length > 80) {
      return 'Escribe un nombre de entre 3 y 80 caracteres.';
    }
    final normalized = trimmedName
        .toLowerCase()
        .replaceAll(RegExp('[áàäâã]'), 'a')
        .replaceAll(RegExp('[éèëê]'), 'e')
        .replaceAll(RegExp('[íìïî]'), 'i')
        .replaceAll(RegExp('[óòöôõ]'), 'o')
        .replaceAll(RegExp('[úùüû]'), 'u')
        .replaceAll('ñ', 'n')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp('[^a-z0-9]'), '');
    if (normalized.length < 2) {
      return 'El nombre debe incluir al menos dos letras o números.';
    }
    if (description.trim().runes.length > 500) {
      return 'La descripción no puede superar 500 caracteres.';
    }
    return null;
  }

  String? get error => validateMeta(name, description);
}

class CommunityDetails {
  const CommunityDetails({
    required this.community,
    required this.createdAt,
    this.ownerId,
    this.ownerName,
  });

  final CommunityItem community;
  final DateTime createdAt;
  final String? ownerId;
  final String? ownerName;
}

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
  Future<List<CommunityItem>> listDirectory({
    CommunityKind? kind,
    String query = '',
    bool onlyMine = false,
    int offset = 0,
    int limit = 20,
  });
  Future<CommunityDetails?> communityDetails(String communityId);
  Future<List<CommunityMember>> listMembers(
    String communityId, {
    int offset = 0,
    int limit = 20,
  });
  Future<String> createCommunity(CommunityDraft draft);
  Future<void> updateCommunity(
    String communityId, {
    required String name,
    required String description,
    required CommunityVisibility visibility,
  });
  Future<void> joinCommunity(String communityId);
  Future<void> leaveCommunity(String communityId);
  Future<void> changeRole(
    String communityId,
    String memberId,
    MembershipRole role,
  );
  Future<List<CommunityEvent>> listEvents(String communityId, {DateTime? from});
  Future<void> reserveEvent(String eventId);
  Future<List<ListingSummary>> listMarketplace(String communityId);
}
