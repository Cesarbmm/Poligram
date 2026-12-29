import 'dart:math';

import 'package:flutter/services.dart';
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
  Future<PostPhoto?> choosePhoto() async {
    final bytes = await const MethodChannel('poligram/post_photo')
        .invokeMethod<Uint8List>('choose');
    return bytes == null ? null : PostPhoto(bytes);
  }

  String _newId() {
    final random = Random.secure();
    return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replaceAllMapped(
      RegExp('[xy]'),
      (match) => (match[0] == 'x' ? random.nextInt(16) : 8 + random.nextInt(4))
          .toRadixString(16),
    );
  }

  @override
  Future<String> publish(Draft draft) async {
    if (draft.error != null) throw ArgumentError(draft.error);
    final bucket = _client.storage.from('post-media');
    String? path;
    try {
      if (draft.photo case final photo?) {
        path = '${_newId()}/${_client.auth.currentUser!.id}.${photo.extension}';
        await bucket.uploadBinary(
          path,
          photo.bytes,
          fileOptions: FileOptions(contentType: photo.mime),
        );
      }
      return await _client.rpc<String>(
        'publish_post',
        params: {
          'draft': {
            'body': draft.body.trim().isNotEmpty
                ? draft.body.trim()
                : draft.poll?.question != null
                ? draft.poll!.question!
                : draft.listingId != null
                ? 'Artículo compartido'
                : 'Foto',
            'listing_id': ?draft.listingId,
            'photo': ?path,
            if (draft.poll case final poll?)
              'poll': {
                'options': poll.options,
                'hours': poll.hours,
                'question': ?poll.question,
              },
            'audience': draft.audience.name,
            'community_id': draft.communityId,
            'tags': draft.tags.toList(),
          },
        },
      );
    } catch (_) {
      if (path != null) {
        // Storage only allows cleanup of the viewer's unattached uploads.
        try {
          await bucket.remove([path]);
        } catch (_) {}
      }
      rethrow;
    }
  }

  @override
  Future<Activity> activity(String id) async {
    final row = await _client.rpc<Map<String, dynamic>>(
      'post_activity',
      params: {'target_id': id},
    );
    return Activity(
      comments: row['comments'],
      reactions: row['reactions'],
      reactionCounts: Map<Reaction, int>.unmodifiable({
        for (final entry
            in ((row['reaction_counts'] as Map?) ?? const {}).entries)
          Reaction.values.byName(entry.key as String): entry.value as int,
      }),
      saved: row['saved'],
      poll: decodePoll(row['poll'] as Map?),
      mine: row['mine'] == null ? null : Reaction.values.byName(row['mine']),
    );
  }

  static PostPoll? decodePoll(Map? row) {
    if (row == null) return null;
    return PostPoll(
      question: row['question'],
      closed: row['closed'],
      mine: row['mine'],
      closesAt: row['closes_at'] == null
          ? null
          : DateTime.parse(row['closes_at']).toUtc(),
      options: List<PollOption>.unmodifiable([
        for (final o in row['options'] as List)
          (
            id: o['id'] as String,
            label: o['label'] as String,
            votes: o['votes'] as int,
          ),
      ]),
    );
  }

  @override
  Future<List<Comment>> comments(String id, int limit) async {
    final rows = await _client
        .from('comments')
        .select('body,created_at,profiles!inner(display_name)')
        .eq('post_id', id)
        .order('created_at')
        .order('id')
        .limit(limit);
    return [
      for (final row in rows)
        (
          author: row['profiles']['display_name'] as String,
          text: row['body'] as String,
          createdAt: DateTime.parse(row['created_at']).toUtc(),
        ),
    ];
  }

  @override
  Future<void> interact(String id, PostAction action, String value) async {
    if (action == PostAction.vote) {
      await _client.rpc(
        'vote_post_poll',
        params: {'target_id': id, 'option_value': value},
      );
      return;
    }
    await _client.rpc(
      'interact_post',
      params: {'target_id': id, 'action': action.name, 'value': value},
    );
  }

  @override
  Future<void> editPost(String id, String body) async {
    await _client.rpc(
      'edit_post',
      params: {'target_id': id, 'body_value': body},
    );
  }

  static ListingSummary decodeListing(Map row) => (
    id: row['id'] as String,
    communityId: row['community_id'] as String,
    title: row['title'] as String,
    priceCents: row['price_cents'] as int,
    status: ListingStatus.values.byName(row['status']),
  );

  @override
  Future<List<ListingSummary>> shareableListings() async {
    final rows = await _client
        .from('marketplace_listings')
        .select('id,community_id,title,price_cents,status')
        .inFilter('status', ['available', 'reserved'])
        .order('created_at', ascending: false)
        .order('id')
        .limit(50);
    return rows.map(decodeListing).toList(growable: false);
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
      listing: row['listing'] == null ? null : decodeListing(row['listing']),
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
