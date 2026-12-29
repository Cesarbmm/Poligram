import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/community_repository.dart';

class SupabaseEvents implements CommunityEventsRepository {
  SupabaseEvents(this.client);
  final SupabaseClient client;

  @override
  Future<String> publish(EventDraft draft) async {
    if (draft.error != null) throw ArgumentError(draft.error);
    return client.rpc<String>(
      'publish_community_event',
      params: {
        'community_value': draft.communityId,
        'title_value': draft.title.trim(),
        'description_value': draft.description.trim(),
        'location_value': draft.location.trim(),
        'starts_value': draft.startsAt.toUtc().toIso8601String(),
        'ends_value': draft.endsAt.toUtc().toIso8601String(),
      },
    );
  }

  @override
  Future<EventDetails?> findEvent(String id) async {
    final row = await client.rpc<Map<String, dynamic>?>(
      'event_details',
      params: {'target_id': id},
    );
    if (row == null) return null;
    return EventDetails(
      event: (
        id: row['id'],
        communityId: row['community_id'],
        title: row['title'],
        location: row['location'],
        startsAt: DateTime.parse(row['starts_at']).toUtc(),
        endsAt: DateTime.parse(row['ends_at']).toUtc(),
        status: EventStatus.values.byName(row['status']),
        capacity: row['capacity'],
      ),
      description: row['description'],
      organizer: row['organizer'],
      community: row['community'],
      participants: row['participants'],
      joined: row['joined'],
      postId: row['post_id'],
    );
  }

  @override
  Future<void> reserveEvent(String id) async {
    await client.rpc('reserve_event', params: {'target_id': id});
  }
}
