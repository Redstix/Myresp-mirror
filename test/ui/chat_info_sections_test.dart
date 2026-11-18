import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/ui/widgets/chat_info_sections.dart';

void main() {
  test('date helpers find exact and nearest messages', () {
    final messages = [
      _message(1, DateTime(2026, 7, 8, 8)),
      _message(2, DateTime(2026, 7, 10, 8)),
    ];

    expect(firstChatMessageOnDate(messages, DateTime(2026, 7, 10))?.msgId, 2);
    expect(nearestChatMessageToDate(messages, DateTime(2026, 7, 9))?.msgId, 1);
  });

  test('older history is requested only for an earlier target date', () {
    final messages = [_message(1, DateTime(2026, 7, 10, 8))];

    expect(
      shouldLoadOlderForChatInfoDate(
        messages,
        DateTime(2026, 7, 8),
        reachedHistoryStart: false,
      ),
      isTrue,
    );
    expect(
      shouldLoadOlderForChatInfoDate(
        messages,
        DateTime(2026, 7, 8),
        reachedHistoryStart: true,
      ),
      isFalse,
    );
  });
}

ChatMessage _message(int id, DateTime createdAt) => ChatMessage(
  fromId: 1,
  sessionId: 2,
  toId: 2,
  sessionType: SessionType.single,
  token: 'token-$id',
  msgId: id,
  kind: MessageKind.singleText,
  typeName: MessageKind.singleText.wireName,
  content: 'test',
  createdTime: createdAt.millisecondsSinceEpoch,
  status: 'OK',
  extend: '',
  sendTime: createdAt.millisecondsSinceEpoch,
  flag: 0,
  read: true,
);
