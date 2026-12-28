import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../communities/domain/repositories/community_repository.dart';
import '../../domain/repositories/feed_repository.dart';

class SupabaseFeed implements FeedRepository {
  SupabaseFeed(this._client);
  final SupabaseClient _client;

  @override
  Future<List<CommunityChoice>> memberships() async {
    final rows = await _client
        .from('community_members')
        .select('community_id,communities!inner(name)')
        .eq('user_id', _client.auth.currentUser!.id);
    return [
      for (final row in rows)
        (
          id: row['community_id'] as String,
          name: row['communities']['name'] as String,
        ),
    ];
  }

  @override
  Future<String> publish(Draft draft) async {
    if (draft.error != null) throw ArgumentError(draft.error);
    return _client.rpc<String>(
      'publish_post',
      params: {
        'draft': {
          'body': draft.body.trim(),
          'audience': draft.audience.name,
          'community_id': draft.communityId,
          'tags': draft.tags.toList(),
        },
      },
    );
  }

  static FeedPost decode(Map<String, dynamic> row) {
    final event = row['event'] as Map?;
    return FeedPost(
      id: row['id'],
      authorId: row['author_id'],
      author: row['author_name'],
      body: row['body'],
      publishedAt: DateTime.parse(row['published_at']).toUtc(),
      snapshot: row['as_of'],
      audience: Audience.values.byName(row['audience']),
      tags: List<String>.unmodifiable(row['tags'] as List),
      eventId: row['event_id'],
      photoPath: row['photo_path'],
      event: event == null
          ? null
          : (
              id: row['event_id'] as String,
              communityId: event['community_id'] as String,
              title: event['title'] as String,
              location: event['location'] as String,
              startsAt: DateTime.parse(event['starts_at']).toUtc(),
              endsAt: DateTime.parse(event['ends_at']).toUtc(),
              status: EventStatus.values.byName(event['status']),
              capacity: event['capacity'] as int?,
            ),
    );
  }

  Future<List<FeedPost>> _load(Map<String, dynamic> params) async {
    final rows = await _client.rpc<List<dynamic>>('feed_page', params: params);
    return rows
        .cast<Map<String, dynamic>>()
        .map(decode)
        .toList(growable: false);
  }

  @override
  Future<List<FeedPost>> rankedFeed({
    int limit = 20,
    int offset = 0,
    String? snapshot,
    FeedSection section = FeedSection.recommended,
  }) => _load({
    'section': section.name,
    'page_size': limit,
    'page_offset': offset,
    'as_of': snapshot,
  });

  @override
  Future<FeedPost?> findPost(String id) async =>
      (await _load({'target_post': id})).singleOrNull;

  @override
  Future<Uri> privatePhoto(String path) async {
    final url = await _client.storage
        .from('post-media')
        .createSignedUrl(path, 60);
    return Uri.parse(url);
  }
}
