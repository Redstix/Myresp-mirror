/// 时间格式化工具。集中此前散落在 thread_list / message_bubble / chat_detail
/// 中的重复逻辑，统一中文展示口径。可注入 [now] 以便测试。
library;

/// 会话列表时间戳：今天显示 `HH:mm`，今年显示 `MM-DD`，更早显示 `yyyy-MM-DD`。
String formatThreadTimestamp(int millis, {DateTime? now}) {
  if (millis <= 0) return '';
  final time = DateTime.fromMillisecondsSinceEpoch(millis);
  final current = now ?? DateTime.now();
  if (_sameDay(time, current)) return _hm(time);
  if (time.year == current.year) {
    return '${_twoDigits(time.month)}-${_twoDigits(time.day)}';
  }
  return '${time.year}-${_twoDigits(time.month)}-${_twoDigits(time.day)}';
}

/// 时钟时间 `HH:mm`，用于消息气泡内的时间戳。
String formatClockTime(DateTime time) => _hm(time);

/// 日期分隔标签：今天 / 昨天 / 今年 `MM月DD日` / 更早 `yyyy年MM月DD日`。
String formatDateHeader(DateTime date, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final today = DateTime(current.year, current.month, current.day);
  final target = DateTime(date.year, date.month, date.day);
  final days = today.difference(target).inDays;
  if (days == 0) return '今天';
  if (days == 1) return '昨天';
  if (date.year == current.year) {
    return '${_twoDigits(date.month)}月${_twoDigits(date.day)}日';
  }
  return '${date.year}年${_twoDigits(date.month)}月${_twoDigits(date.day)}日';
}

String _hm(DateTime time) =>
    '${_twoDigits(time.hour)}:${_twoDigits(time.minute)}';

String _twoDigits(int value) => value.toString().padLeft(2, '0');

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
