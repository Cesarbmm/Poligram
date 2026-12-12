typedef NotificationSummary = ({
  String id,
  String kind,
  String? actorId,
  String? postId,
  String? eventId,
  String? conversationId,
  DateTime createdAt,
  DateTime? readAt,
});

abstract interface class NotificationRepository {
  Future<List<NotificationSummary>> listNotifications({DateTime? before});
  Future<void> markRead(String notificationId);
}
