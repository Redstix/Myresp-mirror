import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_logger.dart';
import '../../core/auth_session.dart';
import '../../core/xy_constants.dart';
import '../xy_api_client.dart';
import 'micro_server_resolver.dart';
import 'push_tcp_protocol.dart';
import 'realtime_client.dart';
import 'realtime_message.dart';

class PushRealtimeClient implements RealtimeConnection {
  PushRealtimeClient({
    required AuthSession session,
    MicroServerResolver? resolver,
    XYApiClient? apiClient,
    Duration heartbeatInterval = XYConstants.pushHeartbeatInterval,
    Duration reconnectDelay = const Duration(seconds: 2),
  }) : _session = session,
       _resolver = resolver ?? MicroServerResolver(),
       _ownsResolver = resolver == null,
       _apiClient = apiClient ?? XYApiClient(session: session),
       _ownsApiClient = apiClient == null,
       _heartbeatInterval = heartbeatInterval,
       _reconnectDelay = reconnectDelay;

  static const _clientIdKeyPrefix = 'push_client_id_';

  final AuthSession _session;
  final MicroServerResolver _resolver;
  final bool _ownsResolver;
  final XYApiClient _apiClient;
  final bool _ownsApiClient;
  final Duration _heartbeatInterval;
  final Duration _reconnectDelay;
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _buffer = Queue<int>();
  final _seenMessageIds = <int>{};

  Socket? _socket;
  StreamSubscription<Uint8List>? _socketSubscription;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  List<({String host, int port})> _endpoints = const [];
  var _nextEndpointIndex = 0;
  var _closedByUser = false;
  var _connecting = false;
  var _reconnectAttempts = 0;
  var _clientId = '';

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  void connect() {
    if (_closedByUser || _connecting || _socket != null) return;
    if (_session.deviceId.isEmpty) {
      AppLogger.realtime('Push realtime skipped: JWT missing device id');
      return;
    }

    _connecting = true;
    AppLogger.realtime(
      'Push realtime connect requested user=${_session.userId} '
      'did=${_session.deviceId}',
    );
    unawaited(_connect());
  }

  Future<void> _connect() async {
    try {
      _clientId = await _loadClientId();
      final endpoint = await _nextEndpoint();
      if (_closedByUser) return;
      AppLogger.realtime(
        'Opening push realtime socket ${endpoint.host}:${endpoint.port}',
      );
      final socket = await Socket.connect(
        endpoint.host,
        endpoint.port,
        timeout: XYConstants.requestTimeout,
      );
      if (_closedByUser) {
        socket.destroy();
        return;
      }
      _socket = socket;
      _buffer.clear();
      _socketSubscription = socket.listen(
        _handleSocketData,
        onError: (error, stackTrace) {
          AppLogger.realtime(
            'Push realtime socket error',
            error: error,
            stackTrace: stackTrace,
          );
          _scheduleReconnect();
        },
        onDone: () {
          AppLogger.realtime('Push realtime socket closed by stream');
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
      _sendAuth();
      _startHeartbeat();
      _reconnectAttempts = 0;
    } catch (error, stackTrace) {
      AppLogger.realtime(
        'Push realtime connect failed',
        error: error,
        stackTrace: stackTrace,
      );
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  Future<({String host, int port})> _nextEndpoint() async {
    if (_endpoints.isEmpty) {
      final resolved = await _resolver.resolveEndpoints(
        XYConstants.pushServiceCode,
      );
      _endpoints = resolved
          .map((endpoint) => endpoint.toTcpEndpoint())
          .toList(growable: false);
      _nextEndpointIndex = 0;
    }
    final endpoint = _endpoints[_nextEndpointIndex % _endpoints.length];
    _nextEndpointIndex = (_nextEndpointIndex + 1) % _endpoints.length;
    AppLogger.realtime(
      'Using push micro server ${endpoint.host}:${endpoint.port} '
      '(${_nextEndpointIndex == 0 ? _endpoints.length : _nextEndpointIndex}/${_endpoints.length})',
    );
    return endpoint;
  }

  void _sendAuth() {
    _send(
      PushTcpProtocol.buildAuthorization(
        accessKey: XYConstants.pushAccessKey,
        securityKey: XYConstants.pushSecurityKey,
        deviceId: _session.deviceId,
        userId: _session.userId,
        clientId: _clientId,
        tags: _session.deviceId,
      ),
    );
    AppLogger.realtime(
      'Push realtime auth sent clientId=${_clientId.isEmpty ? "<empty>" : _clientId}',
    );
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      _send(PushTcpProtocol.buildHeartbeat());
      AppLogger.realtime('Push realtime heartbeat sent');
    });
  }

  void _handleSocketData(Uint8List data) {
    _buffer.addAll(data);
    while (_tryReadPacket()) {}
  }

  bool _tryReadPacket() {
    if (_buffer.length < 4) return false;
    final header = _peek(4);
    final extraLengthSize = (header[3] >> 6) & 0x03;
    final fullHeaderSize = 4 + extraLengthSize;
    if (_buffer.length < fullHeaderSize) return false;

    final extraLengthBytes = Uint8List.fromList(
      _peek(fullHeaderSize).skip(4).toList(growable: false),
    );
    final lengthValue = PushTcpProtocol.decodeLengthValue(
      header[3],
      extraLengthBytes,
    );
    final bodyLength = lengthValue - 3;
    if (bodyLength < 0 || bodyLength > PushTcpProtocol.maxPacketLength) {
      throw PushProtocolException('push body length invalid: $bodyLength');
    }
    if (_buffer.length < fullHeaderSize + bodyLength) return false;

    final frameHeader = Uint8List.fromList(_take(fullHeaderSize));
    final body = Uint8List.fromList(_take(bodyLength));
    final packet = PushTcpProtocol.decodeFrame(frameHeader, body);
    _handlePacket(packet);
    return true;
  }

  void _handlePacket(PushPacket packet) {
    switch (packet.command) {
      case PushTcpProtocol.cmdAuthorizationFeedback:
        _handleAuthFeedback(
          PushTcpProtocol.decodeAuthorizationFeedback(packet.body),
        );
        return;
      case PushTcpProtocol.cmdErrorFeedback:
        final error = PushTcpProtocol.decodeErrorFeedback(packet.body);
        AppLogger.realtime(
          'Push realtime error feedback code=${error.code} '
          'message=${error.message}',
        );
        return;
      case PushTcpProtocol.cmdEcho:
        final echo = PushTcpProtocol.decodeEcho(packet.body);
        AppLogger.realtime(
          'Push realtime echo ack=${echo.ack} isAsk=${echo.isAsk}',
        );
        if (!echo.isAsk) {
          _send(
            PushTcpProtocol.buildEchoResponse(echo, version: packet.version),
          );
        }
        return;
      case PushTcpProtocol.cmdMessage:
        _handleMessageEntries(PushTcpProtocol.decodeMessage(packet.body));
        return;
      default:
        AppLogger.realtime(
          'Push realtime ignored packet cmd=0x${packet.command.toRadixString(16)} '
          'body=${packet.body.length}',
        );
    }
  }

  void _handleAuthFeedback(PushAuthorizationFeedback feedback) {
    AppLogger.realtime(
      'Push realtime auth feedback code=${feedback.code} '
      'success=${feedback.success} clientId=${feedback.clientId}',
    );
    if (!feedback.success || feedback.clientId.isEmpty) return;
    if (feedback.clientId == _clientId) return;
    _clientId = feedback.clientId;
    unawaited(_saveAndRegisterClientId(feedback.clientId));
  }

  void _handleMessageEntries(List<PushMessageEntry> entries) {
    final ackIds = entries.map((entry) => entry.msgId).toList(growable: false);
    final ackSent = _send(PushTcpProtocol.buildMessageFeedback(ackIds));
    AppLogger.realtime(
      'Push realtime message received count=${entries.length} ack=$ackSent',
    );
    if (!ackSent) return;

    for (final entry in entries) {
      if (!_seenMessageIds.add(entry.msgId)) continue;
      final event = RealtimeProtocol.parsePushContent(entry.content, _session);
      if (event == null || _events.isClosed) continue;
      AppLogger.realtime(
        'Push realtime event kind=${event.kind.name} '
        'type=${event.rawType.isEmpty ? "<raw>" : event.rawType} '
        'session=${event.session?.storageKey ?? "<unknown>"}',
      );
      _events.add(event);
    }
  }

  bool _send(Uint8List bytes) {
    final socket = _socket;
    if (socket == null) return false;
    try {
      socket.add(bytes);
      return true;
    } catch (error, stackTrace) {
      AppLogger.realtime(
        'Push realtime send failed',
        error: error,
        stackTrace: stackTrace,
      );
      _scheduleReconnect();
      return false;
    }
  }

  void _scheduleReconnect() {
    if (_closedByUser || _reconnectTimer != null) return;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    unawaited(_socketSubscription?.cancel());
    _socketSubscription = null;
    _socket?.destroy();
    _socket = null;
    _buffer.clear();

    _reconnectAttempts += 1;
    final delay = _reconnectDelay * _reconnectAttempts.clamp(1, 10);
    AppLogger.realtime(
      'Push realtime reconnect attempt $_reconnectAttempts '
      'in ${delay.inMilliseconds}ms',
    );
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      connect();
    });
  }

  Future<String> _loadClientId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_clientIdKey) ?? '';
  }

  Future<void> _saveAndRegisterClientId(String clientId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_clientIdKey, clientId);
      await _apiClient.registerPushClient(
        clientId: clientId,
        deviceId: _session.deviceId,
      );
      AppLogger.realtime('Push client registered');
    } catch (error, stackTrace) {
      AppLogger.realtime(
        'Push client register failed',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  String get _clientIdKey => '$_clientIdKeyPrefix${_session.userId}';

  List<int> _peek(int length) => _buffer.take(length).toList(growable: false);

  List<int> _take(int length) {
    final values = <int>[];
    for (var i = 0; i < length; i++) {
      values.add(_buffer.removeFirst());
    }
    return values;
  }

  @override
  Future<void> close() async {
    AppLogger.realtime('Closing push realtime');
    _closedByUser = true;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    _reconnectTimer = null;
    _heartbeatTimer = null;
    await _socketSubscription?.cancel();
    _socketSubscription = null;
    _socket?.destroy();
    _socket = null;
    _buffer.clear();
    if (_ownsResolver) _resolver.close();
    if (_ownsApiClient) _apiClient.close();
    await _events.close();
  }
}

RealtimeConnection createPushRealtimeConnection(AuthSession session) {
  return PushRealtimeClient(session: session);
}
