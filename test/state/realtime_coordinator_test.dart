import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/realtime/realtime_client.dart';
import 'package:my_resp/data/realtime/realtime_message.dart';
import 'package:my_resp/state/realtime_coordinator.dart';

/// 隔离验证 RealtimeCoordinator 的 500ms 批处理路由：选中会话变化触发
/// 启动刷新 + 当前会话刷新；其他会话仅触发启动刷新；stop 关闭连接。
void main() {
  const selected = ChatThread(
    session: SessionRef(id: 42, type: SessionType.group),
    title: 'Group',
    subtitle: '',
    avatarUrl: '',
    membersCount: 2,
  );

  ({
    RealtimeCoordinator coordinator,
    _FakeRealtimeConnection realtime,
    List<String> calls,
  })
  build() {
    final realtime = _FakeRealtimeConnection();
    final calls = <String>[];
    final coordinator = RealtimeCoordinator(
      factory: (_) => realtime,
      selectedThread: () => selected,
      onRefreshBootstrap: () async => calls.add('bootstrap'),
      onRefreshSelectedMessages: () async => calls.add('messages'),
      onRefreshReadReceipts: (session) async => calls.add('receipts'),
    );
    return (coordinator: coordinator, realtime: realtime, calls: calls);
  }

  test('event on the selected session refreshes home and the chat', () async {
    final env = build();
    env.coordinator.start(AuthSession.fromJwt(_jwt({'uid': '7'})));

    env.realtime.add(
      const RealtimeEvent(
        kind: RealtimeEventKind.messageUpdated,
        session: SessionRef(id: 42, type: SessionType.group),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 650));

    expect(env.calls, ['bootstrap', 'messages']);
    expect(env.realtime.connected, isTrue);
    env.coordinator.stop();
  });

  test('event on another session only refreshes home', () async {
    final env = build();
    env.coordinator.start(AuthSession.fromJwt(_jwt({'uid': '7'})));

    env.realtime.add(
      const RealtimeEvent(
        kind: RealtimeEventKind.messageUpdated,
        session: SessionRef(id: 9, type: SessionType.single),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 650));

    expect(env.calls, ['bootstrap']);
    env.coordinator.stop();
  });

  test('stop closes the underlying connection', () async {
    final env = build();
    env.coordinator.start(AuthSession.fromJwt(_jwt({'uid': '7'})));

    env.coordinator.stop();

    expect(env.realtime.closed, isTrue);
  });
}

class _FakeRealtimeConnection implements RealtimeConnection {
  final _events = StreamController<RealtimeEvent>.broadcast();
  var connected = false;
  var closed = false;

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  void connect() {
    connected = true;
  }

  void add(RealtimeEvent event) => _events.add(event);

  @override
  Future<void> close() async {
    closed = true;
    await _events.close();
  }
}

String _jwt(Map<String, Object?> payload) {
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encoded.signature';
}
