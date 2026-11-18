import '../core/xy_constants.dart';
import 'models.dart';

typedef FullMessageCacheProgressCallback =
    void Function(FullMessageCacheProgress progress);

enum FullMessageCachePhase { idle, running, completed, cancelled }

class FullMessageCacheOptions {
  const FullMessageCacheOptions({
    this.pageSize = maxMessagesPerRequest,
    this.requestDelay = defaultRequestDelay,
  });

  static const maxMessagesPerRequest = XYConstants.maxChatHistoryPageSize;
  static const defaultRequestDelay = Duration(milliseconds: 220);

  final int pageSize;
  final Duration requestDelay;

  int get effectivePageSize {
    return pageSize.clamp(1, maxMessagesPerRequest).toInt();
  }

  Duration get effectiveRequestDelay {
    return requestDelay.isNegative ? Duration.zero : requestDelay;
  }
}

class FullMessageCacheCancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
  }
}

class FullMessageCacheProgress {
  const FullMessageCacheProgress({
    required this.phase,
    required this.totalSessions,
    required this.completedSessions,
    required this.totalMessages,
    this.currentSession,
    this.currentTitle = '',
    this.currentSessionMessages = 0,
    this.lastPageMessages = 0,
  });

  const FullMessageCacheProgress.idle()
    : phase = FullMessageCachePhase.idle,
      totalSessions = 0,
      completedSessions = 0,
      totalMessages = 0,
      currentSession = null,
      currentTitle = '',
      currentSessionMessages = 0,
      lastPageMessages = 0;

  final FullMessageCachePhase phase;
  final int totalSessions;
  final int completedSessions;
  final int totalMessages;
  final SessionRef? currentSession;
  final String currentTitle;
  final int currentSessionMessages;
  final int lastPageMessages;

  bool get isRunning => phase == FullMessageCachePhase.running;

  bool get isFinished {
    return phase == FullMessageCachePhase.completed ||
        phase == FullMessageCachePhase.cancelled;
  }

  double? get sessionFraction {
    if (totalSessions <= 0) return null;
    return completedSessions.clamp(0, totalSessions) / totalSessions;
  }

  String get currentLabel {
    final title = currentTitle.trim();
    if (title.isNotEmpty) return title;
    return currentSession?.storageKey ?? '';
  }

  FullMessageCacheProgress copyWith({
    FullMessageCachePhase? phase,
    int? totalSessions,
    int? completedSessions,
    int? totalMessages,
    SessionRef? currentSession,
    String? currentTitle,
    int? currentSessionMessages,
    int? lastPageMessages,
  }) {
    return FullMessageCacheProgress(
      phase: phase ?? this.phase,
      totalSessions: totalSessions ?? this.totalSessions,
      completedSessions: completedSessions ?? this.completedSessions,
      totalMessages: totalMessages ?? this.totalMessages,
      currentSession: currentSession ?? this.currentSession,
      currentTitle: currentTitle ?? this.currentTitle,
      currentSessionMessages:
          currentSessionMessages ?? this.currentSessionMessages,
      lastPageMessages: lastPageMessages ?? this.lastPageMessages,
    );
  }
}

class FullMessageCacheResult {
  const FullMessageCacheResult({
    required this.totalSessions,
    required this.completedSessions,
    required this.totalMessages,
    required this.cancelled,
  });

  final int totalSessions;
  final int completedSessions;
  final int totalMessages;
  final bool cancelled;
}
