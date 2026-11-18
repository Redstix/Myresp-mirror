import 'realtime_message.dart';

abstract interface class RealtimeConnection {
  Stream<RealtimeEvent> get events;

  void connect();

  Future<void> close();
}
