import 'dart:async';

import '../../core/app_logger.dart';
import '../../core/auth_session.dart';
import 'realtime_client.dart';
import 'realtime_message.dart';

RealtimeConnection createPushRealtimeConnection(AuthSession session) {
  return _UnsupportedPushRealtimeConnection(session);
}

class _UnsupportedPushRealtimeConnection implements RealtimeConnection {
  _UnsupportedPushRealtimeConnection(this._session);

  final AuthSession _session;
  final _events = StreamController<RealtimeEvent>.broadcast();

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  void connect() {
    AppLogger.realtime(
      'Push realtime unsupported on this platform user=${_session.userId}',
    );
  }

  @override
  Future<void> close() async {
    await _events.close();
  }
}
