import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/media/gallery_image.dart';
import '../../domain/repositories/community_repository.dart';
import '../../domain/repositories/event_management_repository.dart';

typedef _Row = Map<String, dynamic>;

class SupabaseEventManagement implements EventManagementRepository {
  SupabaseEventManagement(this.client);
  final SupabaseClient client;

  Future<void> _removeBestEffort(String path) async {
    try {
      await client.storage.from('event-media').remove([path]);
    } catch (_) {
      // Un objeto previo puede pertenecer a otro organizador o ya no existir.
    }
  }

  Future<String> _upload(String eventId, GalleryImage photo) async {
    final path = '$eventId/${newMediaId()}.${photo.extension}';
    await client.storage
        .from('event-media')
        .uploadBinary(
          path,
          photo.bytes,
          fileOptions: FileOptions(contentType: photo.mime, upsert: false),
        );
    return path;
  }

  @override
  Future<GalleryImage?> choosePhoto() => pickGalleryImage();

  @override
  Future<Uri> privatePhoto(String path) async {
    final url = await client.storage
        .from('event-media')
        .createSignedUrl(path, 300);
    return Uri.parse(url);
  }

  @override
  Future<String> publish(ManagedEventDraft draft) async {
    if (draft.error != null) throw ArgumentError(draft.error);
    final photo = draft.photo;
    String? uploadedPath;
    if (photo != null) {
      final eventId = newMediaId();
      uploadedPath = await _upload(eventId, photo);
    }
    try {
      return await client.rpc<String>(
        'publish_community_event',
        params: {
          'community_value': draft.communityId,
          'title_value': draft.title.trim(),
          'description_value': draft.description.trim(),
          'location_value': draft.location.trim(),
          'starts_value': draft.startsAt.toUtc().toIso8601String(),
          'ends_value': draft.endsAt.toUtc().toIso8601String(),
          'capacity_value': draft.capacity,
          'photo_path_value': uploadedPath,
        },
      );
    } catch (_) {
      if (uploadedPath != null) await _removeBestEffort(uploadedPath);
      rethrow;
    }
  }

  @override
  Future<EventDetailView?> findEvent(String id) async {
    final row = await client.rpc<_Row?>(
      'event_details',
      params: {'target_id': id},
    );
    if (row == null) return null;
    final participants = (row['participants'] as num).toInt();
    final seatsTaken = row['seats_taken'] == null
        ? participants
        : (row['seats_taken'] as num).toInt();
    return EventDetailView(
      event: (
        id: row['id'] as String,
        communityId: row['community_id'] as String,
        title: row['title'] as String,
        location: row['location'] as String,
        startsAt: DateTime.parse(row['starts_at'] as String).toUtc(),
        endsAt: DateTime.parse(row['ends_at'] as String).toUtc(),
        status: EventStatus.values.byName(row['status'] as String),
        capacity: row['capacity'] == null
            ? null
            : (row['capacity'] as num).toInt(),
      ),
      description: row['description'] as String,
      organizerId: row['organizer_id'] as String,
      organizer: (row['organizer'] as String?) ?? 'Estudiante',
      community: row['community'] as String,
      participants: participants,
      seatsTaken: seatsTaken,
      joined: row['joined'] as bool,
      canManage: (row['can_manage'] as bool?) ?? false,
      photoPath: row['photo_path'] as String?,
      postId: row['post_id'] as String?,
    );
  }

  @override
  Future<void> updateEvent(
    EventUpdateDraft draft, {
    String? previousPhotoPath,
  }) async {
    if (draft.error != null) throw ArgumentError(draft.error);
    String? uploadedPath;
    if (draft.photo != null) {
      uploadedPath = await _upload(draft.eventId, draft.photo!);
    }
    try {
      await client.rpc(
        'update_event',
        params: {
          'target_id': draft.eventId,
          'title_value': draft.title.trim(),
          'description_value': draft.description.trim(),
          'location_value': draft.location.trim(),
          'starts_value': draft.startsAt.toUtc().toIso8601String(),
          'ends_value': draft.endsAt.toUtc().toIso8601String(),
          'capacity_value': draft.capacity,
          'photo_path_value': uploadedPath,
          'clear_photo': uploadedPath == null && draft.clearPhoto,
        },
      );
      if ((uploadedPath != null || draft.clearPhoto) &&
          previousPhotoPath != null) {
        await _removeBestEffort(previousPhotoPath);
      }
    } catch (_) {
      if (uploadedPath != null) await _removeBestEffort(uploadedPath);
      rethrow;
    }
  }

  @override
  Future<void> setEventStatus(String id, EventStatus status) async {
    await client.rpc(
      'set_event_status',
      params: {'target_id': id, 'status_value': status.name},
    );
  }

  @override
  Future<void> reserveEvent(String id) async {
    await client.rpc('reserve_event', params: {'target_id': id});
  }

  @override
  Future<void> cancelReservation(String id) async {
    await client.rpc('cancel_event_reservation', params: {'target_id': id});
  }

  @override
  Future<List<MyEventItem>> listMyEvents({
    MyEventsScope scope = MyEventsScope.upcoming,
    int offset = 0,
    int limit = 20,
  }) async {
    final dynamic data = await client.rpc(
      'my_events',
      params: {
        'scope_value': scope.name,
        'page_size': limit,
        'page_offset': offset,
      },
    );
    return (data as List).cast<_Row>().map((row) {
      final participants = (row['participants'] as num).toInt();
      final seatsTaken = row['seats_taken'] == null
          ? participants
          : (row['seats_taken'] as num).toInt();
      return (
        event: (
          id: row['id'] as String,
          communityId: row['community_id'] as String,
          title: row['title'] as String,
          location: row['location'] as String,
          startsAt: DateTime.parse(row['starts_at'] as String).toUtc(),
          endsAt: DateTime.parse(row['ends_at'] as String).toUtc(),
          status: EventStatus.values.byName(row['status'] as String),
          capacity: row['capacity'] == null
              ? null
              : (row['capacity'] as num).toInt(),
        ),
        communityName: row['community_name'] as String,
        participants: participants,
        seatsTaken: seatsTaken,
        photoPath: row['photo_path'] as String?,
        joined: row['joined'] as bool,
        isOrganizer: row['is_organizer'] as bool,
        canManage: row['can_manage'] as bool,
      );
    }).toList();
  }

  @override
  Future<List<EventParticipant>> listParticipants(
    String eventId, {
    int offset = 0,
    int limit = 20,
  }) async {
    final dynamic data = await client.rpc(
      'event_participants_page',
      params: {'target_id': eventId, 'page_size': limit, 'page_offset': offset},
    );
    return (data as List).cast<_Row>().map((row) {
      return (
        userId: row['user_id'] as String,
        displayName: (row['display_name'] as String?) ?? 'Estudiante',
        nickname: (row['nickname'] as String?) ?? '',
        avatarPath: row['avatar_path'] as String?,
        joinedAt: DateTime.parse(row['joined_at'] as String).toUtc(),
      );
    }).toList();
  }
}
