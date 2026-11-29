import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/message_model.dart';

class SupabaseChatDataSource {
  final SupabaseClient _client;

  const SupabaseChatDataSource(this._client);

  Future<bool> canAccessChat(String planId) async {
    if (_client.auth.currentUser == null) {
      return false;
    }

    final response = await _client.rpc(
      'puede_acceder_chat',
      params: {'p_plan_id': planId},
    );

    return response as bool;
  }

  Future<List<MessageModel>> getMessages(String planId) async {
    final response = await _client.rpc(
      'consultar_mensajes_plan',
      params: {'p_plan_id': planId},
    );

    return (response as List)
        .map(
          (row) => MessageModel.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<void> sendMessage({
    required String planId,
    required String content,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw StateError('Debes iniciar sesión para enviar mensajes.');
    }

    await _client.from('mensaje').insert({
      'id_plan': planId,
      'id_usuario': user.id,
      'contenido': content,
    });
  }
}
