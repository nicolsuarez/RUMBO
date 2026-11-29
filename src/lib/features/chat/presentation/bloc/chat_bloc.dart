// ignore_for_file: prefer_initializing_formals
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/usecases/chat_usecases.dart';
import 'chat_event.dart';
import 'chat_state.dart';

class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final CanAccessChat _canAccessChat;
  final GetMessages _getMessages;
  final SendMessage _sendMessage;

  String? _planId;
  bool _busy = false;

  ChatBloc({
    required CanAccessChat canAccessChat,
    required GetMessages getMessages,
    required SendMessage sendMessage,
  }) : _canAccessChat = canAccessChat,
       _getMessages = getMessages,
       _sendMessage = sendMessage,
       super(const ChatInitial()) {
    on<ChatOpened>(_onOpened);
    on<ChatRefreshed>(_onRefreshed);
    on<ChatMessageSent>(_onMessageSent);
  }

  Future<void> _onOpened(ChatOpened event, Emitter<ChatState> emit) async {
    if (_busy) return;

    _busy = true;
    _planId = event.planId;
    emit(const ChatLoading());

    try {
      final authorized = await _canAccessChat(event.planId);

      if (!authorized) {
        emit(const ChatUnauthorized());
        return;
      }

      final messages = await _getMessages(event.planId);

      emit(ChatLoaded(messages: messages));
    } catch (_) {
      emit(const ChatError('No fue posible cargar la conversación.'));
    } finally {
      _busy = false;
    }
  }

  Future<void> _onRefreshed(
    ChatRefreshed event,
    Emitter<ChatState> emit,
  ) async {
    final planId = _planId;
    final current = state;

    if (planId == null || _busy) return;

    _busy = true;

    if (current is ChatLoaded) {
      emit(ChatLoaded(messages: current.messages, isRefreshing: true));
    } else {
      emit(const ChatLoading());
    }

    try {
      final authorized = await _canAccessChat(planId);

      if (!authorized) {
        emit(const ChatUnauthorized());
        return;
      }

      final messages = await _getMessages(planId);

      emit(ChatLoaded(messages: messages));
    } catch (_) {
      emit(const ChatError('No fue posible actualizar la conversación.'));
    } finally {
      _busy = false;
    }
  }

  Future<void> _onMessageSent(
    ChatMessageSent event,
    Emitter<ChatState> emit,
  ) async {
    final planId = _planId;
    final current = state;

    if (planId == null || current is! ChatLoaded || _busy) {
      return;
    }

    _busy = true;
    var sent = false;

    emit(ChatLoaded(messages: current.messages, isSending: true));

    try {
      final authorized = await _canAccessChat(planId);

      if (!authorized) {
        emit(const ChatUnauthorized());
        return;
      }

      await _sendMessage(planId: planId, content: event.content);

      sent = true;

      final messages = await _getMessages(planId);

      emit(ChatLoaded(messages: messages, sendSucceeded: true));
    } on ArgumentError catch (error) {
      emit(
        ChatLoaded(
          messages: current.messages,
          errorMessage: error.message.toString(),
        ),
      );
    } catch (_) {
      if (sent) {
        emit(
          ChatLoaded(
            messages: const [],
            sendSucceeded: true,
            errorMessage: 'Mensaje enviado. Actualiza la conversación.',
          ),
        );
      } else {
        emit(
          const ChatError(
            'No fue posible enviar el mensaje. '
            'Actualiza la conversación e inténtalo nuevamente.',
          ),
        );
      }
    } finally {
      _busy = false;
    }
  }
}
