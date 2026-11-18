import '../../core/auth_session.dart';
import 'push_realtime_client_stub.dart'
    if (dart.library.io) 'push_realtime_client.dart';
import 'realtime_client.dart';

RealtimeConnection createDefaultRealtimeConnection(AuthSession session) {
  return createPushRealtimeConnection(session);
}
