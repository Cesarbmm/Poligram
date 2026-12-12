enum ConversationKind { direct, group }

enum SharedKind { post, event }

typedef SharedReference = ({SharedKind kind, String id});

typedef ConversationSummary = ({
  String id,
  ConversationKind kind,
  String? title,
});

typedef ConversationMessage = ({
  String id,
  String conversationId,
  String senderId,
  String? text,
  String? imagePath,
  SharedReference? reference,
  DateTime createdAt,
});

abstract interface class MessagingRepository {
  Future<List<ConversationSummary>> listConversations();
  Stream<ConversationMessage> subscribeMessages(String conversationId);
  Future<List<ConversationMessage>> listMessages(
    String conversationId, {
    DateTime? before,
  });
  Future<void> sendMessage(
    String conversationId, {
    required String clientMessageId,
    String? text,
    String? imagePath,
    SharedReference? reference,
  });
  Future<void> requestConversation(String userId);
}
