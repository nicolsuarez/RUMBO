import '../entities/message_entity.dart';
import '../repositories/chat_repository.dart';

class CanAccessChat {
  final ChatRepository _repository;

  const CanAccessChat(this._repository);

  Future<bool> call(String planId) {
    return _repository.canAccessChat(planId);
  }
}

class GetMessages {
  final ChatRepository _repository;

  const GetMessages(this._repository);

  Future<List<MessageEntity>> call(String planId) {
    return _repository.getMessages(planId);
  }
}

class SendMessage {
  final ChatRepository _repository;

  const SendMessage(this._repository);

  Future<void> call({required String planId, required String content}) async {
    final normalizedContent = content.trim();

    if (normalizedContent.isEmpty) {
      throw ArgumentError('El mensaje no puede estar vacío.');
    }

    if (normalizedContent.runes.length > 2000) {
      throw ArgumentError('El mensaje no puede superar los 2000 caracteres.');
    }

    await _repository.sendMessage(planId: planId, content: normalizedContent);
  }
}
