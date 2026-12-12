class FeedPost {
  const FeedPost({
    required this.id,
    required this.authorId,
    required this.author,
    required this.body,
    required this.publishedAt,
    this.eventId,
    this.photoPath,
  });

  final String id;
  final String authorId;
  final String author;
  final String body;
  final DateTime publishedAt;
  final String? eventId;
  final String? photoPath;
}

abstract interface class FeedRepository {
  Future<List<FeedPost>> rankedFeed({int limit = 20});
  Future<FeedPost?> findPost(String id);
  Future<Uri> privatePhoto(String path);
}
