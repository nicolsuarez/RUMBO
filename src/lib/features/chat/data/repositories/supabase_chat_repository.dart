import '../../domain/entities/message_entity.dart';
import '../../domain/repositories/chat_repository.dart';
import '../datasources/supabase_chat_data_source.dart';

class SupabaseChatRepository implements ChatRepository {
  final SupabaseChatDataSource _dataSource;

  const SupabaseChatRepository(this._dataSource);

  @override
  Future<bool> canAccessChat(String planId) {
    return _dataSource.canAccessChat(planId);
  }

  @override
  Future<List<MessageEntity>> getMessages(String planId) {
    return _dataSource.getMessages(planId);
  }

  @override
  Future<void> sendMessage({required String planId, required String content}) {
    return _dataSource.sendMessage(planId: planId, content: content);
  }
}
