import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/ui/widgets/chat_message_display_data.dart';
import 'package:my_resp/ui/widgets/message_type_filter.dart';

/// 纯数据层单测：脱离 widget 树验证展示列表构建（历史头/日期/未读分隔、图片
/// 预览收集、定位索引、聚类）与日期/类型查找。
void main() {
  group('chatMessageKey', () {
    test('prefers msgId, then token, then local fallback', () {
      expect(chatMessageKey(_text(msgId: 5, token: 't')), 'msg:5');
      expect(chatMessageKey(_text(msgId: 0, token: 'tok')), 'token:tok');
      final local = _text(msgId: 0, token: '', createdTime: 99);
      expect(chatMessageKey(local), 'local:42:99:3');
    });
  });

  group('ChatMessageDisplayData.build', () {
    test('starts with a history header and groups by day', () {
      final data = ChatMessageDisplayData.build(
        version: 1,
        source: [
          _text(msgId: 1, at: DateTime(2026, 6, 6, 9)),
          _text(msgId: 2, at: DateTime(2026, 6, 6, 10)),
          _text(msgId: 3, at: DateTime(2026, 6, 7, 9)),
        ],
        filter: ChatMessageTypeFilter.all,
        initialUnreadCount: 0,
        showUnreadSeparator: false,
      );

      expect(data.items.first, isA<HistoryHeaderItem>());
      expect(data.items.whereType<MessageDateItem>().length, 2);
      expect(data.items.whereType<MessageBubbleItem>().length, 3);
      expect(data.messages.length, 3);
    });

    test('inserts the unread separator before the last unread messages', () {
      final data = ChatMessageDisplayData.build(
        version: 1,
        source: [
          _text(msgId: 1, at: DateTime(2026, 6, 6, 9)),
          _text(msgId: 2, at: DateTime(2026, 6, 6, 10)),
          _text(msgId: 3, at: DateTime(2026, 6, 6, 11)),
        ],
        filter: ChatMessageTypeFilter.all,
        initialUnreadCount: 2,
        showUnreadSeparator: true,
      );

      final separators = data.items.whereType<UnreadSeparatorItem>().toList();
      expect(separators.single.count, 2);
      // 分隔出现在第 2 条气泡之前（最后 2 条为未读）。
      final separatorIndex = data.items.indexWhere(
        (item) => item is UnreadSeparatorItem,
      );
      final bubblesBefore = data.items
          .take(separatorIndex)
          .whereType<MessageBubbleItem>()
          .length;
      expect(bubblesBefore, 1);
    });

    test('omits the unread separator when disabled', () {
      final data = ChatMessageDisplayData.build(
        version: 1,
        source: [_text(msgId: 1, at: DateTime(2026, 6, 6, 9))],
        filter: ChatMessageTypeFilter.all,
        initialUnreadCount: 5,
        showUnreadSeparator: false,
      );
      expect(data.items.whereType<UnreadSeparatorItem>(), isEmpty);
    });

    test('collects network image payloads into preview items', () {
      final data = ChatMessageDisplayData.build(
        version: 1,
        source: [
          _text(msgId: 1, at: DateTime(2026, 6, 6, 9)),
          _image(
            msgId: 2,
            url: 'https://files.example.test/a.png',
            at: DateTime(2026, 6, 6, 10),
          ),
        ],
        filter: ChatMessageTypeFilter.all,
        initialUnreadCount: 0,
        showUnreadSeparator: false,
      );

      expect(data.imagePreviewItems.length, 1);
      expect(data.imagePreviewItems.single.url, 'https://files.example.test/a.png');
      expect(data.imagePreviewItems.single.id, 'msg:2');
    });

    test('filter restricts displayed messages and the lookup indexes', () {
      final data = ChatMessageDisplayData.build(
        version: 1,
        source: [
          _text(msgId: 1, at: DateTime(2026, 6, 6, 9)),
          _image(
            msgId: 2,
            url: 'https://files.example.test/a.png',
            at: DateTime(2026, 6, 6, 10),
          ),
        ],
        filter: ChatMessageTypeFilter.image,
        initialUnreadCount: 0,
        showUnreadSeparator: false,
      );

      expect(data.messages.map((m) => m.msgId), [2]);
      expect(data.displayedIndexByKey.keys, ['msg:2']);
      expect(data.builderIndexByKey.containsKey('msg:2'), isTrue);
      expect(data.builderIndexByKey.containsKey('msg:1'), isFalse);
    });

    test('matches reflects the cache key', () {
      final source = [_text(msgId: 1, at: DateTime(2026, 6, 6, 9))];
      final data = ChatMessageDisplayData.build(
        version: 3,
        source: source,
        filter: ChatMessageTypeFilter.all,
        initialUnreadCount: 0,
        showUnreadSeparator: false,
      );

      expect(
        data.matches(
          version: 3,
          filter: ChatMessageTypeFilter.all,
          sourceLength: 1,
          firstKey: 'msg:1',
          lastKey: 'msg:1',
        ),
        isTrue,
      );
      expect(
        data.matches(
          version: 4,
          filter: ChatMessageTypeFilter.all,
          sourceLength: 1,
          firstKey: 'msg:1',
          lastKey: 'msg:1',
        ),
        isFalse,
      );
    });
  });

  group('chatMessageClusterPosition', () {
    test('groups consecutive same-sender messages within six minutes', () {
      final messages = [
        _text(msgId: 1, fromId: 3, at: DateTime(2026, 6, 6, 9, 0)),
        _text(msgId: 2, fromId: 3, at: DateTime(2026, 6, 6, 9, 1)),
        _text(msgId: 3, fromId: 3, at: DateTime(2026, 6, 6, 9, 2)),
      ];
      expect(
        chatMessageClusterPosition(messages, 0),
        MessageClusterPosition.first,
      );
      expect(
        chatMessageClusterPosition(messages, 1),
        MessageClusterPosition.middle,
      );
      expect(
        chatMessageClusterPosition(messages, 2),
        MessageClusterPosition.last,
      );
    });

    test('different senders stay single', () {
      final messages = [
        _text(msgId: 1, fromId: 3, at: DateTime(2026, 6, 6, 9, 0)),
        _text(msgId: 2, fromId: 4, at: DateTime(2026, 6, 6, 9, 1)),
      ];
      expect(
        chatMessageClusterPosition(messages, 0),
        MessageClusterPosition.single,
      );
      expect(
        chatMessageClusterPosition(messages, 1),
        MessageClusterPosition.single,
      );
    });

    test('a six-minute gap breaks the cluster', () {
      final messages = [
        _text(msgId: 1, fromId: 3, at: DateTime(2026, 6, 6, 9, 0)),
        _text(msgId: 2, fromId: 3, at: DateTime(2026, 6, 6, 9, 7)),
      ];
      expect(
        chatMessageClusterPosition(messages, 0),
        MessageClusterPosition.single,
      );
    });
  });

  group('date lookups', () {
    final messages = [
      _text(msgId: 1, at: DateTime(2026, 6, 5, 9)),
      _image(
        msgId: 2,
        url: 'https://files.example.test/a.png',
        at: DateTime(2026, 6, 6, 9),
      ),
      _text(msgId: 3, at: DateTime(2026, 6, 7, 9)),
    ];

    test('firstMessageOnDate honours the type filter', () {
      expect(
        firstMessageOnDate(
          messages,
          DateTime(2026, 6, 6),
          ChatMessageTypeFilter.all,
        )?.msgId,
        2,
      );
      // 当天没有文本消息。
      expect(
        firstMessageOnDate(
          messages,
          DateTime(2026, 6, 6),
          ChatMessageTypeFilter.text,
        ),
        isNull,
      );
    });

    test('nearestMessageToDate returns the closest matching message', () {
      expect(
        nearestMessageToDate(
          messages,
          DateTime(2026, 6, 6),
          ChatMessageTypeFilter.text,
        )?.msgId,
        anyOf(1, 3),
      );
    });

    test('shouldLoadOlderForDate respects history start and earliest', () {
      expect(
        shouldLoadOlderForDate(
          messages,
          DateTime(2026, 6, 1),
          reachedHistoryStart: false,
        ),
        isTrue,
      );
      expect(
        shouldLoadOlderForDate(
          messages,
          DateTime(2026, 6, 1),
          reachedHistoryStart: true,
        ),
        isFalse,
      );
      expect(
        shouldLoadOlderForDate(
          messages,
          DateTime(2026, 6, 7),
          reachedHistoryStart: false,
        ),
        isFalse,
      );
    });
  });
}

ChatMessage _text({
  required int msgId,
  int fromId = 3,
  String token = '',
  DateTime? at,
  int? createdTime,
}) {
  return ChatMessage(
    fromId: fromId,
    sessionId: 42,
    toId: 42,
    sessionType: SessionType.group,
    token: token,
    msgId: msgId,
    kind: MessageKind.groupText,
    typeName: MessageKind.groupText.wireName,
    content: 'message $msgId',
    createdTime: createdTime ?? (at ?? DateTime(2026, 6, 6, 9)).millisecondsSinceEpoch,
    status: 'OK',
    extend: '',
    sendTime: 0,
    flag: 0,
    read: true,
  );
}

ChatMessage _image({
  required int msgId,
  required String url,
  required DateTime at,
}) {
  return ChatMessage(
    fromId: 7,
    sessionId: 42,
    toId: 42,
    sessionType: SessionType.group,
    token: '',
    msgId: msgId,
    kind: MessageKind.groupImage,
    typeName: MessageKind.groupImage.wireName,
    content: jsonEncode({
      'serverimg_url': url,
      'img_width': 320,
      'img_height': 240,
    }),
    createdTime: at.millisecondsSinceEpoch,
    status: 'OK',
    extend: '',
    sendTime: 0,
    flag: 0,
    read: true,
  );
}
