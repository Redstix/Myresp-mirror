import 'models.dart';

class ChatHistoryPage {
  const ChatHistoryPage({
    required this.messages,
    required this.reachedHistoryStart,
  });

  static const empty = ChatHistoryPage(
    messages: <ChatMessage>[],
    reachedHistoryStart: false,
  );

  final List<ChatMessage> messages;
  final bool reachedHistoryStart;
}
