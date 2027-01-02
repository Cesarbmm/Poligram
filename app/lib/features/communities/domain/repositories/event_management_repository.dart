import '../../../../core/media/gallery_image.dart';
import 'community_repository.dart';

enum MyEventsScope {
  upcoming('Próximos'),
  organized('Organizados'),
  past('Pasados');

  const MyEventsScope(this.label);
  final String label;
}

String eventStatusLabel(EventStatus status) => switch (status) {
  EventStatus.scheduled => 'Programado',
  EventStatus.cancelled => 'Cancelado',
  EventStatus.completed => 'Completado',
};

typedef MyEventItem = ({
  CommunityEvent event,
  String communityName,
  int participants,
  int seatsTaken,
  String? photoPath,
  bool joined,
  bool isOrganizer,
  bool canManage,
});

typedef EventParticipant = ({
  String userId,
  String displayName,
  String nickname,
  String? avatarPath,
  DateTime joinedAt,
});

class EventDetailView {
  const EventDetailView({
    required this.event,
    required this.description,
    required this.organizerId,
    required this.organizer,
    required this.community,
    required this.participants,
    required this.seatsTaken,
    required this.joined,
    required this.canManage,
    this.photoPath,
    this.postId,
  });

  final CommunityEvent event;
  final String description;
  final String organizerId;
  final String organizer;
  final String community;
  final int participants;
  final int seatsTaken;
  final bool joined;
  final bool canManage;
  final String? photoPath;
  final String? postId;

  bool get isFull => event.capacity != null && seatsTaken >= event.capacity!;
}

class ManagedEventDraft {
  const ManagedEventDraft({
    required this.communityId,
    required this.title,
    required this.description,
    required this.location,
    required this.startsAt,
    required this.endsAt,
    this.capacity,
    this.photo,
  });

  final String? communityId;
  final String title;
  final String description;
  final String location;
  final DateTime startsAt;
  final DateTime endsAt;
  final int? capacity;
  final GalleryImage? photo;

  String? get error {
    if (communityId == null || communityId!.isEmpty) {
      return 'Selecciona una comunidad organizadora.';
    }
    final titleLen = title.trim().runes.length;
    if (titleLen < 1 || titleLen > 120) {
      return 'Escribe un título de entre 1 y 120 caracteres.';
    }
    final descLen = description.trim().runes.length;
    if (descLen < 1 || descLen > 5000) {
      return 'Escribe una descripción de entre 1 y 5000 caracteres.';
    }
    final locLen = location.trim().runes.length;
    if (locLen < 1 || locLen > 200) {
      return 'Escribe un lugar de entre 1 y 200 caracteres.';
    }
    if (!endsAt.isAfter(startsAt)) {
      return 'La hora de fin debe ser posterior al inicio.';
    }
    if (!startsAt.isAfter(DateTime.now().toUtc())) {
      return 'La fecha y hora de inicio deben ser futuras.';
    }
    if (capacity != null && (capacity! < 1 || capacity! > 10000)) {
      return 'El cupo debe estar entre 1 y 10 000 asistentes.';
    }
    return null;
  }
}

class EventUpdateDraft {
  const EventUpdateDraft({
    required this.eventId,
    required this.title,
    required this.description,
    required this.location,
    required this.startsAt,
    required this.endsAt,
    required this.seatsTaken,
    this.capacity,
    this.photo,
    this.clearPhoto = false,
    this.startsChanged = false,
  });

  final String eventId;
  final String title;
  final String description;
  final String location;
  final DateTime startsAt;
  final DateTime endsAt;
  final int seatsTaken;
  final int? capacity;
  final GalleryImage? photo;
  final bool clearPhoto;
  final bool startsChanged;

  String? get error {
    final titleLen = title.trim().runes.length;
    if (titleLen < 1 || titleLen > 120) {
      return 'Escribe un título de entre 1 y 120 caracteres.';
    }
    final descLen = description.trim().runes.length;
    if (descLen < 1 || descLen > 5000) {
      return 'Escribe una descripción de entre 1 y 5000 caracteres.';
    }
    final locLen = location.trim().runes.length;
    if (locLen < 1 || locLen > 200) {
      return 'Escribe un lugar de entre 1 y 200 caracteres.';
    }
    if (!endsAt.isAfter(startsAt)) {
      return 'La hora de fin debe ser posterior al inicio.';
    }
    if (startsChanged && !startsAt.isAfter(DateTime.now().toUtc())) {
      return 'La nueva fecha y hora de inicio deben ser futuras.';
    }
    if (capacity != null && (capacity! < 1 || capacity! > 10000)) {
      return 'El cupo debe estar entre 1 y 10 000 asistentes.';
    }
    if (capacity != null && capacity! < seatsTaken) {
      return 'El cupo no puede ser menor a los asistentes confirmados ($seatsTaken).';
    }
    return null;
  }
}

abstract interface class EventManagementRepository {
  Future<GalleryImage?> choosePhoto();
  Future<Uri> privatePhoto(String path);
  Future<String> publish(ManagedEventDraft draft);
  Future<EventDetailView?> findEvent(String id);
  Future<void> updateEvent(EventUpdateDraft draft, {String? previousPhotoPath});
  Future<void> setEventStatus(String id, EventStatus status);
  Future<void> reserveEvent(String id);
  Future<void> cancelReservation(String id);
  Future<List<MyEventItem>> listMyEvents({
    MyEventsScope scope = MyEventsScope.upcoming,
    int offset = 0,
    int limit = 20,
  });
  Future<List<EventParticipant>> listParticipants(
    String eventId, {
    int offset = 0,
    int limit = 20,
  });
}
