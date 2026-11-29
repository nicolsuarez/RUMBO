import 'package:flutter_test/flutter_test.dart';
import 'package:rumbo/features/chat/domain/entities/message_entity.dart';
import 'package:rumbo/features/chat/domain/repositories/chat_repository.dart';
import 'package:rumbo/features/chat/domain/usecases/chat_usecases.dart';
import 'package:rumbo/features/chat/presentation/bloc/chat_bloc.dart';
import 'package:rumbo/features/chat/presentation/bloc/chat_event.dart';
import 'package:rumbo/features/chat/presentation/bloc/chat_state.dart';

class FakeChatRepository implements ChatRepository {
  bool authorized = true;
  bool failLoading = false;
  bool failSending = false;

  int readCalls = 0;

  final List<MessageEntity> messages = [];

  @override
  Future<bool> canAccessChat(String planId) async {
    return authorized;
  }

  @override
  Future<List<MessageEntity>> getMessages(String planId) async {
    readCalls++;

    if (failLoading) {
      throw StateError('Loading failed');
    }

    return List.of(messages);
  }

  @override
  Future<void> sendMessage({
    required String planId,
    required String content,
  }) async {
    if (failSending) {
      throw StateError('Sending failed');
    }

    messages.add(
      MessageEntity(
        id: '${messages.length + 1}',
        planId: planId,
        userId: 'user-1',
        content: content,
        sentAt: DateTime.utc(2026, 11, 29),
        senderName: 'Test user',
      ),
    );
  }
}

void main() {
  late FakeChatRepository repository;
  late ChatBloc bloc;

  setUp(() {
    repository = FakeChatRepository();

    bloc = ChatBloc(
      canAccessChat: CanAccessChat(repository),
      getMessages: GetMessages(repository),
      sendMessage: SendMessage(repository),
    );
  });

  tearDown(() async {
    await bloc.close();
  });

  Future<void> openChat() async {
    final loaded = bloc.stream.firstWhere((state) => state is ChatLoaded);

    bloc.add(const ChatOpened('plan-1'));

    await loaded;
  }

  test('Starts with initial state', () {
    expect(bloc.state, isA<ChatInitial>());
  });

  test('Loads an authorized conversation', () async {
    final expectation = expectLater(
      bloc.stream,
      emitsInOrder([isA<ChatLoading>(), isA<ChatLoaded>()]),
    );

    bloc.add(const ChatOpened('plan-1'));

    await expectation;
  });

  test('Denies unauthorized access without reading messages', () async {
    repository.authorized = false;

    final expectation = expectLater(
      bloc.stream,
      emitsInOrder([isA<ChatLoading>(), isA<ChatUnauthorized>()]),
    );

    bloc.add(const ChatOpened('plan-1'));

    await expectation;

    expect(repository.readCalls, 0);
  });

  test('Handles loading errors', () async {
    repository.failLoading = true;

    final expectation = expectLater(
      bloc.stream,
      emitsInOrder([isA<ChatLoading>(), isA<ChatError>()]),
    );

    bloc.add(const ChatOpened('plan-1'));

    await expectation;
  });

  test('Sends a message and reloads the conversation', () async {
    await openChat();

    final result = bloc.stream.firstWhere(
      (state) => state is ChatLoaded && state.sendSucceeded,
    );

    bloc.add(const ChatMessageSent('Hola grupo'));

    final state = await result as ChatLoaded;

    expect(state.messages, hasLength(1));
    expect(state.messages.first.content, 'Hola grupo');
    expect(state.isSending, isFalse);
  });

  test('Handles sending errors', () async {
    await openChat();

    repository.failSending = true;

    final result = bloc.stream.firstWhere((state) => state is ChatError);

    bloc.add(const ChatMessageSent('Hola grupo'));

    expect(await result, isA<ChatError>());
  });

  test('Refresh checks authorization again', () async {
    await openChat();

    repository.authorized = false;

    final result = bloc.stream.firstWhere((state) => state is ChatUnauthorized);

    bloc.add(const ChatRefreshed());

    expect(await result, isA<ChatUnauthorized>());
  });
}
