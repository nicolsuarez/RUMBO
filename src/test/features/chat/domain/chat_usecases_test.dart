import 'package:flutter_test/flutter_test.dart';
import 'package:rumbo/features/chat/domain/entities/message_entity.dart';
import 'package:rumbo/features/chat/domain/repositories/chat_repository.dart';
import 'package:rumbo/features/chat/domain/usecases/chat_usecases.dart';

class FakeChatRepository implements ChatRepository {
  bool authorized = true;
  int sendCalls = 0;

  final List<MessageEntity> messages = [];

  @override
  Future<bool> canAccessChat(String planId) async {
    return authorized;
  }

  @override
  Future<List<MessageEntity>> getMessages(String planId) async {
    if (!authorized) {
      throw StateError('Unauthorized');
    }

    return messages.where((message) => message.planId == planId).toList();
  }

  @override
  Future<void> sendMessage({
    required String planId,
    required String content,
  }) async {
    if (!authorized) {
      throw StateError('Unauthorized');
    }

    sendCalls++;

    messages.add(
      MessageEntity(
        id: '$sendCalls',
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
  late CanAccessChat canAccess;
  late GetMessages getMessages;
  late SendMessage sendMessage;

  setUp(() {
    repository = FakeChatRepository();
    canAccess = CanAccessChat(repository);
    getMessages = GetMessages(repository);
    sendMessage = SendMessage(repository);
  });

  test('Allows authorized users', () async {
    expect(await canAccess('plan-1'), isTrue);
  });

  test('Denies unauthorized users', () async {
    repository.authorized = false;

    expect(await canAccess('plan-1'), isFalse);
  });

  test('Returns an empty conversation', () async {
    expect(await getMessages('plan-1'), isEmpty);
  });

  test('Sends and retrieves a message', () async {
    await sendMessage(planId: 'plan-1', content: 'Hola grupo');

    final messages = await getMessages('plan-1');

    expect(messages, hasLength(1));
    expect(messages.first.content, 'Hola grupo');
  });

  test('Trims message content', () async {
    await sendMessage(planId: 'plan-1', content: '  Hola grupo  ');

    expect(repository.messages.first.content, 'Hola grupo');
  });

  test('Rejects empty messages', () async {
    await expectLater(
      sendMessage(planId: 'plan-1', content: ''),
      throwsArgumentError,
    );

    expect(repository.sendCalls, 0);
  });

  test('Rejects whitespace-only messages', () async {
    await expectLater(
      sendMessage(planId: 'plan-1', content: '   '),
      throwsArgumentError,
    );

    expect(repository.sendCalls, 0);
  });

  test('Rejects messages exceeding 2000 characters', () async {
    await expectLater(
      sendMessage(planId: 'plan-1', content: List.filled(2001, 'a').join()),
      throwsArgumentError,
    );

    expect(repository.sendCalls, 0);
  });

  test('Accepts messages with exactly 2000 characters', () async {
    await sendMessage(planId: 'plan-1', content: List.filled(2000, 'a').join());

    expect(repository.sendCalls, 1);
  });

  test('Keeps messages separated by plan', () async {
    await sendMessage(planId: 'plan-1', content: 'First plan');
    await sendMessage(planId: 'plan-2', content: 'Second plan');

    final messages = await getMessages('plan-1');

    expect(messages, hasLength(1));
    expect(messages.first.content, 'First plan');
  });

  test('Propagates unauthorized sending errors', () async {
    repository.authorized = false;

    await expectLater(
      sendMessage(planId: 'plan-1', content: 'Unauthorized'),
      throwsStateError,
    );

    expect(repository.sendCalls, 0);
  });
}
