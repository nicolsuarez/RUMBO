class MessageEntity {
  final String id;
  final String planId;
  final String userId;
  final String content;
  final DateTime sentAt;
  final String senderName;

  const MessageEntity({
    required this.id,
    required this.planId,
    required this.userId,
    required this.content,
    required this.sentAt,
    required this.senderName,
  });
}
