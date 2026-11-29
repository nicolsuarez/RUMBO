import '../entities/message_entity.dart';

abstract class ChatRepository {
  Future<bool> canAccessChat(String planId);

  Future<List<MessageEntity>> getMessages(String planId);

  Future<void> sendMessage({required String planId, required String content});
}
