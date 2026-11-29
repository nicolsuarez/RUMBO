import 'package:flutter_test/flutter_test.dart';
import 'package:rumbo/features/chat/data/models/message_model.dart';

void main() {
  Map<String, dynamic> messageJson() {
    return {
      'id_mensaje': 'message-1',
      'id_plan': 'plan-1',
      'id_usuario': 'user-1',
      'contenido': 'Hola grupo',
      'fecha_hora': '2026-11-29T12:00:00Z',
      'nombre_remitente': 'Chloe',
    };
  }

  test('Maps Supabase message fields correctly', () {
    final message = MessageModel.fromJson(messageJson());

    expect(message.id, 'message-1');
    expect(message.planId, 'plan-1');
    expect(message.userId, 'user-1');
    expect(message.content, 'Hola grupo');
    expect(message.senderName, 'Chloe');
    expect(message.sentAt, DateTime.utc(2026, 11, 29, 12));
  });

  test('Uses fallback name when sender name is missing', () {
    final json = messageJson();
    json.remove('nombre_remitente');

    final message = MessageModel.fromJson(json);

    expect(message.senderName, 'Usuario');
  });

  test('Rejects invalid message timestamps', () {
    final json = messageJson();
    json['fecha_hora'] = 'invalid-date';

    expect(() => MessageModel.fromJson(json), throwsFormatException);
  });
}
