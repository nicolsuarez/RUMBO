abstract class ChatEvent {
  const ChatEvent();
}

class ChatOpened extends ChatEvent {
  final String planId;

  const ChatOpened(this.planId);
}

class ChatRefreshed extends ChatEvent {
  const ChatRefreshed();
}

class ChatMessageSent extends ChatEvent {
  final String content;

  const ChatMessageSent(this.content);
}
