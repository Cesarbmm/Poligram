import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/backend.dart';
import '../../../../core/media/gallery_image.dart';
import '../../../auth/presentation/providers/account.dart';
import '../../../feed/domain/repositories/feed_repository.dart';
import '../../../feed/presentation/providers/feed.dart';
import '../../data/repositories/supabase_event_management.dart';
import '../../domain/repositories/community_repository.dart';
import '../../domain/repositories/event_management_repository.dart';

String eventErrorMessage(Object error, String fallback) {
  if (error is PostgrestException && error.code == '22023') {
    final msg = error.message.trim();
    if (msg.isNotEmpty) return msg;
  }
  if (error is PostgrestException && error.code == '42501') {
    return 'No tienes permisos para realizar esta acción.';
  }
  return fallback;
}

final eventManagementRepository = Provider<EventManagementRepository>(
  (ref) => SupabaseEventManagement(ref.watch(backend)),
);

final eventDetailView = FutureProvider.autoDispose
    .family<EventDetailView?, String>((ref, id) {
      ref.watch(account.select((a) => a.value?.profile?.id));
      ref.watch(recommendationRevision);
      return ref.watch(eventManagementRepository).findEvent(id);
    });

final eventCoverUrl = FutureProvider.autoDispose.family<Uri, String>((
  ref,
  path,
) {
  ref.watch(account.select((a) => a.value?.profile?.id));
  ref.watch(recommendationRevision);
  return ref.watch(eventManagementRepository).privatePhoto(path);
});

typedef MyEventsQuery = ({MyEventsScope scope, int offset, int limit});

final myEvents = FutureProvider.autoDispose
    .family<List<MyEventItem>, MyEventsQuery>((ref, query) {
      ref.watch(account.select((a) => a.value?.profile?.id));
      ref.watch(recommendationRevision);
      return ref
          .watch(eventManagementRepository)
          .listMyEvents(
            scope: query.scope,
            offset: query.offset,
            limit: query.limit,
          );
    });

typedef EventParticipantsQuery = ({String eventId, int offset, int limit});

final eventParticipants = FutureProvider.autoDispose
    .family<List<EventParticipant>, EventParticipantsQuery>((ref, query) {
      ref.watch(account.select((a) => a.value?.profile?.id));
      ref.watch(recommendationRevision);
      return ref
          .watch(eventManagementRepository)
          .listParticipants(
            query.eventId,
            offset: query.offset,
            limit: query.limit,
          );
    });

class EventManagementActions extends Notifier<bool> {
  @override
  bool build() => false;

  void _invalidateEvent(String id) {
    ref.invalidate(eventDetailView(id));
    ref.invalidate(eventDetails(id));
    ref.invalidate(eventParticipants);
    ref.invalidate(myEvents);
    ref.invalidate(publicationsRevision);
    ref.invalidate(feed);
  }

  Future<GalleryImage?> choosePhoto() async {
    if (state) return null;
    state = true;
    try {
      return await ref.read(eventManagementRepository).choosePhoto();
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<String?> publish(ManagedEventDraft draft) async {
    if (state || draft.error != null) return null;
    state = true;
    try {
      final id = await ref.read(eventManagementRepository).publish(draft);
      if (!ref.mounted) return null;
      ref.invalidate(myEvents);
      ref.invalidate(publicationsRevision);
      ref.invalidate(feed);
      ref.read(feedSection.notifier).select(FeedSection.recommended);
      return id;
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<void> update(
    EventUpdateDraft draft, {
    String? previousPhotoPath,
  }) async {
    if (state || draft.error != null) return;
    state = true;
    try {
      await ref
          .read(eventManagementRepository)
          .updateEvent(draft, previousPhotoPath: previousPhotoPath);
      if (ref.mounted) _invalidateEvent(draft.eventId);
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<void> setStatus(String id, EventStatus status) async {
    if (state) return;
    state = true;
    try {
      await ref.read(eventManagementRepository).setEventStatus(id, status);
      if (ref.mounted) _invalidateEvent(id);
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<void> reserve(String id) async {
    if (state) return;
    state = true;
    try {
      await ref.read(eventManagementRepository).reserveEvent(id);
      if (ref.mounted) _invalidateEvent(id);
    } finally {
      if (ref.mounted) state = false;
    }
  }

  Future<void> cancelReservation(String id) async {
    if (state) return;
    state = true;
    try {
      await ref.read(eventManagementRepository).cancelReservation(id);
      if (ref.mounted) _invalidateEvent(id);
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final eventManagementActions =
    NotifierProvider.autoDispose<EventManagementActions, bool>(
      EventManagementActions.new,
    );
