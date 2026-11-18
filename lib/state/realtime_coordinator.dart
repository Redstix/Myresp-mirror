import 'dart:async';

import '../core/app_logger.dart';
import '../core/auth_session.dart';
import '../data/models.dart';
import '../data/realtime/realtime_client.dart';
import '../data/realtime/realtime_message.dart';

/// 实时推送的连接工厂（与 [AppController] 的同名 typedef 等价的函数类型）。
typedef RealtimeConnectionFactory =
    RealtimeConnection Function(AuthSession session);

/// 实时推送协调器：负责连接的启停、推送事件入队、以及 500ms 的批处理合并刷新。
///
/// 跨领域的刷新动作（启动数据 / 当前会话消息 / 已读回执）与「当前选中会话」
/// 的读取都通过回调注入，使本类不直接依赖 [AppController]、启动域或会话域，
/// 也便于独立单测。时序与原 `AppController` 内实现逐行一致。
class RealtimeCoordinator {
  RealtimeCoordinator({
    required RealtimeConnectionFactory factory,
    required ChatThread? Function() selectedThread,
    required Future<void> Function() onRefreshBootstrap,
    required Future<void> Function() onRefreshSelectedMessages,
    required Future<void> Function(SessionRef session) onRefreshReadReceipts,
  }) : _factory = factory,
       _selectedThread = selectedThread,
       _onRefreshBootstrap = onRefreshBootstrap,
       _onRefreshSelectedMessages = onRefreshSelectedMessages,
       _onRefreshReadReceipts = onRefreshReadReceipts;

  final RealtimeConnectionFactory _factory;
  final ChatThread? Function() _selectedThread;
  final Future<void> Function() _onRefreshBootstrap;
  final Future<void> Function() _onRefreshSelectedMessages;
  final Future<void> Function(SessionRef session) _onRefreshReadReceipts;

  RealtimeConnection? _realtime;
  StreamSubscription<RealtimeEvent>? _realtimeSubscription;
  Timer? _realtimeRefreshTimer;
  bool _realtimeRefreshBusy = false;
  final Set<String> _realtimeChangedSessions = {};
  var _realtimeNeedsBootstrapRefresh = false;

  void start(AuthSession session) {
    stop();
    AppLogger.realtime('Starting realtime connection user=${session.userId}');
    final realtime = _factory(session);
    _realtime = realtime;
    _realtimeSubscription = realtime.events.listen(_handleRealtimeEvent);
    realtime.connect();
  }

  void _handleRealtimeEvent(RealtimeEvent event) {
    if (event.kind == RealtimeEventKind.unknown) return;
    AppLogger.realtime(
      'Queue realtime refresh kind=${event.kind.name} '
      'type=${event.rawType.isEmpty ? "<raw>" : event.rawType} '
      'session=${event.session?.storageKey ?? "<unknown>"}',
    );
    final session = event.session;
    if (session != null) {
      _realtimeChangedSessions.add(session.storageKey);
    }
    _realtimeNeedsBootstrapRefresh =
        _realtimeNeedsBootstrapRefresh || event.refreshesBootstrap;
    _scheduleRealtimeRefresh();
  }

  void _scheduleRealtimeRefresh() {
    if (_realtimeRefreshTimer != null) return;
    _realtimeRefreshTimer = Timer(
      const Duration(milliseconds: 500),
      () => unawaited(_flushRealtimeRefresh()),
    );
  }

  Future<void> _flushRealtimeRefresh() async {
    if (_realtimeRefreshBusy) {
      _scheduleRealtimeRefresh();
      return;
    }

    _realtimeRefreshTimer?.cancel();
    _realtimeRefreshTimer = null;
    final shouldRefreshBootstrap = _realtimeNeedsBootstrapRefresh;
    final changedSessions = Set<String>.of(_realtimeChangedSessions);
    _realtimeNeedsBootstrapRefresh = false;
    _realtimeChangedSessions.clear();
    if (!shouldRefreshBootstrap && changedSessions.isEmpty) return;

    _realtimeRefreshBusy = true;
    try {
      AppLogger.realtime(
        'Flush realtime refresh bootstrap=$shouldRefreshBootstrap '
        'sessions=${changedSessions.isEmpty ? "<none>" : changedSessions.join(",")}',
      );
      final selected = _selectedThread();
      final selectedChanged =
          selected != null &&
          (changedSessions.isEmpty ||
              changedSessions.contains(selected.session.storageKey));

      if (shouldRefreshBootstrap) {
        AppLogger.realtime('Refreshing thread list from realtime event');
        await _onRefreshBootstrap();
      }
      if (selectedChanged) {
        AppLogger.realtime(
          'Refreshing selected chat from realtime event '
          'session=${selected.session.storageKey}',
        );
        await _onRefreshSelectedMessages();
      } else if (selected != null &&
          shouldRefreshBootstrap &&
          changedSessions.contains(selected.session.storageKey)) {
        AppLogger.realtime(
          'Refreshing read receipts from realtime event '
          'session=${selected.session.storageKey}',
        );
        await _onRefreshReadReceipts(selected.session);
      }
    } finally {
      _realtimeRefreshBusy = false;
      if (_realtimeNeedsBootstrapRefresh ||
          _realtimeChangedSessions.isNotEmpty) {
        _scheduleRealtimeRefresh();
      }
    }
  }

  void stop() {
    if (_realtime != null || _realtimeSubscription != null) {
      AppLogger.realtime('Stopping realtime connection');
    }
    _realtimeRefreshTimer?.cancel();
    _realtimeRefreshTimer = null;
    _realtimeRefreshBusy = false;
    _realtimeNeedsBootstrapRefresh = false;
    _realtimeChangedSessions.clear();
    unawaited(_realtimeSubscription?.cancel());
    _realtimeSubscription = null;
    unawaited(_realtime?.close());
    _realtime = null;
  }
}
