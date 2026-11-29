import '../../domain/entities/message_entity.dart';

class MessageModel extends MessageEntity {
  const MessageModel({
    required super.id,
    required super.planId,
    required super.userId,
    required super.content,
    required super.sentAt,
    required super.senderName,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id_mensaje'] as String,
      planId: json['id_plan'] as String,
      userId: json['id_usuario'] as String,
      content: json['contenido'] as String,
      sentAt: DateTime.parse(json['fecha_hora'] as String),
      senderName: (json['nombre_remitente'] as String?) ?? 'Usuario',
    );
  }
}
