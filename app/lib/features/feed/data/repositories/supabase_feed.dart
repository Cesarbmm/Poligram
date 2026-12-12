import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/repositories/feed_repository.dart';

class SupabaseFeed implements FeedRepository {
  SupabaseFeed(this._client);
  final SupabaseClient _client;

  FeedPost _post(Map<String, dynamic> row) => FeedPost(
    id: row['id'] as String,
    authorId: row['author_id'] as String,
    author: row['author_name'] as String,
    body: row['body'] as String,
    publishedAt: DateTime.parse(row['published_at'] as String),
    eventId: row['event_id'] as String?,
    photoPath: row['photo_path'] as String?,
  );

  @override
  Future<List<FeedPost>> rankedFeed({int limit = 20}) async {
    final rows = await _client.rpc<List<dynamic>>(
      'ranked_feed',
      params: {'item_limit': limit},
    );
    return rows.map((row) => _post(row as Map<String, dynamic>)).toList();
  }

  @override
  Future<FeedPost?> findPost(String id) async {
    final row = await _client
        .from('posts')
        .select(
          'id, author_id, body, published_at, event_id, profiles(display_name), post_media(object_path)',
        )
        .eq('id', id)
        .maybeSingle();
    if (row == null) return null;
    final photos = row['post_media'] as List<dynamic>;
    return _post({
      ...row,
      'author_name': (row['profiles'] as Map)['display_name'],
      'photo_path': photos.firstOrNull?['object_path'],
    });
  }

  @override
  Future<Uri> privatePhoto(String path) async {
    final url = await _client.storage
        .from('post-media')
        .createSignedUrl(path, 60);
    return Uri.parse(url);
  }
}
