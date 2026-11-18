import 'dart:math' as math;

import '../../data/models.dart';
import '../media/image_preview_item.dart';
import 'message_type_filter.dart';

/// 气泡在「同一发送者连续消息簇」中的位置，决定圆角与头像/昵称的呈现。
///
/// 定义在此纯数据模块（而非 `message_bubble.dart`）以便聚类逻辑与气泡 widget
/// 都能复用，且本模块可脱离 widget 树单测。
enum MessageClusterPosition {
  single,
  first,
  middle,
  last;

  bool get startsCluster => this == single || this == first;
  bool get endsCluster => this == single || this == last;
}

/// 聊天消息列表项的稳定标识：优先 msgId，其次 token，最后用本地字段兜底。
String chatMessageKey(ChatMessage message) {
  if (message.msgId > 0) return 'msg:${message.msgId}';
  if (message.token.isNotEmpty) return 'token:${message.token}';
  return 'local:${message.sessionId}:${message.createdTime}:${message.fromId}';
}

/// 展示列表中的一项：历史头 / 日期分隔 / 未读分隔 / 消息气泡。
sealed class ChatMessageListItem {}

class HistoryHeaderItem extends ChatMessageListItem {}

class MessageDateItem extends ChatMessageListItem {
  MessageDateItem(this.date);

  final DateTime date;
}

class UnreadSeparatorItem extends ChatMessageListItem {
  UnreadSeparatorItem(this.count);

  final int count;
}

class MessageBubbleItem extends ChatMessageListItem {
  MessageBubbleItem(this.message, this.clusterPosition);

  final ChatMessage message;
  final MessageClusterPosition clusterPosition;
}

/// 由原始消息列表派生的不可变展示数据。
///
/// 包含「从上到下」的展示项序列（`[历史头, 日期, 气泡, ...]`，reverse 列表渲染
/// 时再倒序取用）、图片预览集合，以及供定位用的两套索引。`version`/`filter`/
/// `sourceLength`/`firstKey`/`lastKey` 构成缓存键，配合 [matches] 复用结果。
class ChatMessageDisplayData {
  const ChatMessageDisplayData({
    required this.version,
    required this.filter,
    required this.sourceLength,
    required this.firstKey,
    required this.lastKey,
    required this.messages,
    required this.items,
    required this.imagePreviewItems,
    required this.builderIndexByKey,
    required this.displayedIndexByKey,
  });

  final int version;
  final ChatMessageTypeFilter filter;
  final int sourceLength;
  final String? firstKey;
  final String? lastKey;
  final List<ChatMessage> messages;
  final List<ChatMessageListItem> items;
  final List<ImagePreviewItem> imagePreviewItems;
  final Map<String, int> builderIndexByKey;
  final Map<String, int> displayedIndexByKey;

  /// 缓存键是否与给定输入一致（命中则可复用，避免重建展示列表）。
  bool matches({
    required int version,
    required ChatMessageTypeFilter filter,
    required int sourceLength,
    required String? firstKey,
    required String? lastKey,
  }) {
    return this.version == version &&
        this.filter == filter &&
        this.sourceLength == sourceLength &&
        this.firstKey == firstKey &&
        this.lastKey == lastKey;
  }

  /// 由 [source] 原始消息构建展示数据。[showUnreadSeparator] 为否时（类型筛选 /
  /// 搜索态）不插入未读分隔；[initialUnreadCount] 为打开会话时记录的未读条数。
  static ChatMessageDisplayData build({
    required int version,
    required List<ChatMessage> source,
    required ChatMessageTypeFilter filter,
    required int initialUnreadCount,
    required bool showUnreadSeparator,
  }) {
    final sourceLength = source.length;
    final firstKey = source.isEmpty ? null : chatMessageKey(source.first);
    final lastKey = source.isEmpty ? null : chatMessageKey(source.last);

    final displayedMessages = filter.filter(source);
    final items = <ChatMessageListItem>[HistoryHeaderItem()];
    final chronologicalItemIndexByKey = <String, int>{};
    final displayedIndexByKey = <String, int>{};
    final imagePreviewItems = <ImagePreviewItem>[];
    final unreadStartIndex = _unreadStartIndex(
      displayedMessages,
      showUnreadSeparator: showUnreadSeparator,
      initialUnreadCount: initialUnreadCount,
    );
    DateTime? previousDate;
    for (var index = 0; index < displayedMessages.length; index += 1) {
      final message = displayedMessages[index];
      final messageKey = chatMessageKey(message);
      final createdAt = message.createdAt;
      if (createdAt != null && !_sameDate(createdAt, previousDate)) {
        items.add(MessageDateItem(createdAt));
        previousDate = createdAt;
      }
      if (unreadStartIndex == index) {
        items.add(UnreadSeparatorItem(initialUnreadCount));
      }
      chronologicalItemIndexByKey[messageKey] = items.length;
      displayedIndexByKey[messageKey] = index;
      items.add(
        MessageBubbleItem(
          message,
          chatMessageClusterPosition(displayedMessages, index),
        ),
      );
      final payload = message.payload;
      if ((payload.type == ChatMessagePayloadType.image ||
              payload.type == ChatMessagePayloadType.note) &&
          _isNetworkUrl(payload.url)) {
        imagePreviewItems.add(
          ImagePreviewItem(
            id: messageKey,
            url: payload.url.trim(),
            width: payload.width,
            height: payload.height,
          ),
        );
      }
    }
    final itemCount = items.length;
    final builderIndexByKey = {
      for (final entry in chronologicalItemIndexByKey.entries)
        entry.key: itemCount - 1 - entry.value,
    };
    return ChatMessageDisplayData(
      version: version,
      filter: filter,
      sourceLength: sourceLength,
      firstKey: firstKey,
      lastKey: lastKey,
      messages: displayedMessages,
      items: items,
      imagePreviewItems: List.unmodifiable(imagePreviewItems),
      builderIndexByKey: Map.unmodifiable(builderIndexByKey),
      displayedIndexByKey: Map.unmodifiable(displayedIndexByKey),
    );
  }
}

int? _unreadStartIndex(
  List<ChatMessage> displayedMessages, {
  required bool showUnreadSeparator,
  required int initialUnreadCount,
}) {
  if (!showUnreadSeparator) return null;
  if (initialUnreadCount <= 0 || displayedMessages.isEmpty) return null;
  final unreadCount = math.min(initialUnreadCount, displayedMessages.length);
  return displayedMessages.length - unreadCount;
}

/// 计算第 [index] 条消息在连续消息簇中的位置（与前/后是否同簇）。
MessageClusterPosition chatMessageClusterPosition(
  List<ChatMessage> messages,
  int index,
) {
  final previous = index > 0 ? messages[index - 1] : null;
  final current = messages[index];
  final next = index + 1 < messages.length ? messages[index + 1] : null;
  final joinsPrevious =
      previous != null && _belongsToSameCluster(previous, current);
  final joinsNext = next != null && _belongsToSameCluster(current, next);
  if (joinsPrevious && joinsNext) return MessageClusterPosition.middle;
  if (joinsPrevious) return MessageClusterPosition.last;
  if (joinsNext) return MessageClusterPosition.first;
  return MessageClusterPosition.single;
}

bool _belongsToSameCluster(ChatMessage first, ChatMessage second) {
  if (first.fromId != second.fromId) return false;
  final firstTime = first.createdAt;
  final secondTime = second.createdAt;
  if (firstTime == null || secondTime == null) return false;
  if (!_sameDate(firstTime, secondTime)) return false;
  return secondTime.difference(firstTime).inMinutes.abs() < 6;
}

bool _sameDate(DateTime date, DateTime? other) {
  return other != null &&
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;
}

bool _isNetworkUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

/// 在已加载消息中，返回 [date] 当天首条匹配 [filter] 的消息（无则 null）。
ChatMessage? firstMessageOnDate(
  List<ChatMessage> messages,
  DateTime date,
  ChatMessageTypeFilter filter,
) {
  final range = MessageDayRange.from(date);
  for (
    var index = lowerBoundByCreatedTime(messages, range.startMillis);
    index < messages.length;
    index += 1
  ) {
    final message = messages[index];
    if (message.createdTime >= range.endMillis) break;
    if (!filter.accepts(message)) continue;
    if (message.createdTime >= range.startMillis) return message;
  }
  return null;
}

/// 在已加载消息中，返回离 [date] 当天最近、且匹配 [filter] 的消息（无则 null）。
ChatMessage? nearestMessageToDate(
  List<ChatMessage> messages,
  DateTime date,
  ChatMessageTypeFilter filter,
) {
  final targetMillis = DateTime(
    date.year,
    date.month,
    date.day,
  ).millisecondsSinceEpoch;
  ChatMessage? before;
  ChatMessage? after;
  for (final message in messages) {
    if (!filter.accepts(message)) continue;
    if (message.createdTime < targetMillis) {
      before = message;
      continue;
    }
    after = message;
    break;
  }
  return _nearerMessage(targetMillis, before: before, after: after);
}

ChatMessage? _nearerMessage(
  int targetMillis, {
  required ChatMessage? before,
  required ChatMessage? after,
}) {
  if (before == null) return after;
  if (after == null) return before;
  final beforeDistance = (targetMillis - before.createdTime).abs();
  final afterDistance = (after.createdTime - targetMillis).abs();
  if (afterDistance < beforeDistance) return after;
  return before;
}

/// 当请求日期早于已加载的最早消息、且历史未到头时，提示应继续向前加载。
bool shouldLoadOlderForDate(
  List<ChatMessage> messages,
  DateTime date, {
  required bool reachedHistoryStart,
}) {
  if (reachedHistoryStart || messages.isEmpty) return false;
  final earliest = firstValidCreatedTime(messages);
  if (earliest == null) return false;
  return earliest > MessageDayRange.from(date).startMillis;
}

/// 在按 createdTime 升序排列的消息中，二分定位首个 >= [createdTime] 的下标。
int lowerBoundByCreatedTime(List<ChatMessage> messages, int createdTime) {
  var low = 0;
  var high = messages.length;
  while (low < high) {
    final mid = low + ((high - low) >> 1);
    if (messages[mid].createdTime < createdTime) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low;
}

int? firstValidCreatedTime(List<ChatMessage> messages) {
  for (final message in messages) {
    if (message.createdTime > 0) return message.createdTime;
  }
  return null;
}

/// 某一天的毫秒区间 `[startMillis, endMillis)`（本地时区零点起算一天）。
class MessageDayRange {
  MessageDayRange._(this.startMillis, this.endMillis);

  factory MessageDayRange.from(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    return MessageDayRange._(
      start.millisecondsSinceEpoch,
      start.add(const Duration(days: 1)).millisecondsSinceEpoch,
    );
  }

  final int startMillis;
  final int endMillis;
}
