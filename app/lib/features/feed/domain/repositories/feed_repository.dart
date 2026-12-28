import '../../../communities/domain/repositories/community_repository.dart';

enum FeedSection {
  recommended('Para ti'),
  friends('Amigos'),
  saved('Guardados');

  const FeedSection(this.label);
  final String label;
}

enum Audience {
  institution('Toda la EPN'),
  friends('Solo amigos'),
  self('Solo yo'),
  community('Comunidad');

  const Audience(this.label);
  final String label;
}

class FeedPost {
  const FeedPost({
    required this.id,
    required this.authorId,
    required this.author,
    required this.body,
    required this.publishedAt,
    this.eventId,
    this.photoPath,
    this.event,
    this.snapshot,
    this.audience = Audience.institution,
    this.tags = const [],
  });
  final String id;
  final String authorId;
  final String author;
  final String body;
  final DateTime publishedAt;
  final String? snapshot;
  final Audience audience;
  final List<String> tags;
  final String? eventId;
  final CommunityEvent? event;
  final String? photoPath;
}

abstract interface class FeedRepository {
  Future<List<FeedPost>> rankedFeed({
    int limit = 20,
    int offset = 0,
    String? snapshot,
    FeedSection section = FeedSection.recommended,
  });
  Future<FeedPost?> findPost(String id);
  Future<Uri> privatePhoto(String path);
}
