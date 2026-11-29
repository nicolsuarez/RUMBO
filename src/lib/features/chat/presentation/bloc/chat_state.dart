import '../../domain/entities/message_entity.dart';

abstract class ChatState {
  const ChatState();
}

class ChatInitial extends ChatState {
  const ChatInitial();
}

class ChatLoading extends ChatState {
  const ChatLoading();
}

class ChatUnauthorized extends ChatState {
  const ChatUnauthorized();
}

class ChatLoaded extends ChatState {
  final List<MessageEntity> messages;
  final bool isSending;
  final bool isRefreshing;
  final String? errorMessage;
  final bool sendSucceeded;

  const ChatLoaded({
    required this.messages,
    this.isSending = false,
    this.isRefreshing = false,
    this.errorMessage,
    this.sendSucceeded = false,
  });
}

class ChatError extends ChatState {
  final String message;

  const ChatError(this.message);
}
