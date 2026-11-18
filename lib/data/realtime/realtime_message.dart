import 'dart:convert';

import '../../core/auth_session.dart';
import '../json_utils.dart';
import '../models.dart';

enum RealtimeEventKind {
  messageUpdated,
  readReceiptUpdated,
  contactsUpdated,
  groupsUpdated,
  unknown,
}

class RealtimeEvent {
  const RealtimeEvent({
    required this.kind,
    this.session,
    this.rawType = '',
    this.rawPayload,
  });

  final RealtimeEventKind kind;
  final SessionRef? session;
  final String rawType;
  final Object? rawPayload;

  bool get refreshesBootstrap =>
      kind == RealtimeEventKind.messageUpdated ||
      kind == RealtimeEventKind.contactsUpdated ||
      kind == RealtimeEventKind.groupsUpdated ||
      kind == RealtimeEventKind.readReceiptUpdated;

  bool matches(SessionRef session) {
    final target = this.session;
    return target == null || target == session;
  }
}

class RealtimeProtocol {
  const RealtimeProtocol._();

  static const _messageTypes = {
    'newMessage',
    'newGroupMessage',
    'messageRevoke',
    'groupMessageRevoke',
    'refresh',
    'chatControl',
    'newServiceMessage',
  };
  static const _readReceiptTypes = {'singleMessageRead', 'groupMessageRead'};
  static const _contactTypes = {
    'newMakeFriendRequest',
    'agreeMakeFriendRequest',
    'friendshipDeparted',
  };
  static const _groupTypes = {
    'groupChanged',
    'groupDisbanded',
    'groupMemberLeaved',
    'newGroupMemberJoined',
    'groupPurviewChange',
    'groupTransferAgree',
    'groupTransferApply',
  };

  static RealtimeEvent? parsePushContent(String content, AuthSession session) {
    final decoded = _tryDecode(content.trim());
    if (decoded is! Map) return null;
    final payload = asObject(decoded);
    return _eventFromPushPayload(payload, session);
  }

  static RealtimeEvent? _eventFromPushPayload(
    Map<String, Object?> payload,
    AuthSession session,
  ) {
    final basePayload = _unwrapBasePushPayload(payload, session);
    if (basePayload == null) {
      return RealtimeEvent(
        kind: RealtimeEventKind.messageUpdated,
        session: _sessionFromPayload(payload),
        rawPayload: payload,
      );
    }

    final type = basePayload.type;
    final businessPayload = basePayload.payload;
    final eventSession =
        _sessionFromPayload(businessPayload) ?? _sessionFromPayload(payload);
    if (_messageTypes.contains(type)) {
      return RealtimeEvent(
        kind: RealtimeEventKind.messageUpdated,
        session: eventSession,
        rawType: type,
        rawPayload: businessPayload,
      );
    }
    if (_readReceiptTypes.contains(type)) {
      return RealtimeEvent(
        kind: RealtimeEventKind.readReceiptUpdated,
        session: eventSession,
        rawType: type,
        rawPayload: businessPayload,
      );
    }
    if (_contactTypes.contains(type)) {
      return RealtimeEvent(
        kind: RealtimeEventKind.contactsUpdated,
        rawType: type,
        rawPayload: businessPayload,
      );
    }
    if (_groupTypes.contains(type)) {
      return RealtimeEvent(
        kind: RealtimeEventKind.groupsUpdated,
        session: eventSession,
        rawType: type,
        rawPayload: businessPayload,
      );
    }
    return RealtimeEvent(
      kind: RealtimeEventKind.unknown,
      session: eventSession,
      rawType: type,
      rawPayload: businessPayload,
    );
  }

  static _BusinessPayload? _unwrapBasePushPayload(
    Map<String, Object?> payload,
    AuthSession session,
  ) {
    final userId = asInt(payload['userId']);
    if (userId > 0 && userId != session.userId) return null;

    final subMsgType = asString(payload['subMsgType']);
    final rawPayload = payload['payload'];
    if (subMsgType.isEmpty) {
      final type = asString(payload['type']);
      if (type.isEmpty) return null;
      return _BusinessPayload(type, _decodedObject(payload['payload']));
    }

    Object? decodedPayload = _decodedObject(rawPayload);
    if (subMsgType == 'app-notification' && decodedPayload is Map) {
      decodedPayload = _decodedObject(decodedPayload['payload']);
    }
    if (decodedPayload is! Map) return null;
    final object = asObject(decodedPayload);
    final type = asString(object['type']);
    if (type.isEmpty) return null;
    return _BusinessPayload(type, _decodedObject(object['payload']));
  }

  static SessionRef? _sessionFromPayload(Object? payload) {
    if (payload is! Map) return null;
    final object = asObject(payload);
    final wireType = asString(
      object['sessionType'],
    ).ifEmpty(asString(object['type']));
    if (wireType.trim().toUpperCase() == 'SERVICE') return null;
    final explicitType = _sessionTypeFromWire(wireType);
    final groupId = _firstInt(object, const ['groupId', 'groupID']);
    if (groupId > 0) return SessionRef(id: groupId, type: SessionType.group);

    final sessionId = _firstInt(object, const ['sessionId', 'peerId', 'id']);
    if (sessionId <= 0) return null;
    return SessionRef(id: sessionId, type: explicitType ?? SessionType.single);
  }

  static SessionType? _sessionTypeFromWire(String value) {
    final normalized = value.trim().toUpperCase();
    return switch (normalized) {
      'GROUP' || '1' => SessionType.group,
      'SINGLE' || '0' => SessionType.single,
      _ => null,
    };
  }

  static int _firstInt(Map<String, Object?> object, List<String> keys) {
    for (final key in keys) {
      final value = asInt(object[key]);
      if (value > 0) return value;
    }
    return 0;
  }

  static Object? _tryDecode(String text) {
    try {
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }

  static Object? _decodedObject(Object? value) {
    if (value is String) return _tryDecode(value) ?? value;
    return value;
  }
}

class _BusinessPayload {
  const _BusinessPayload(this.type, this.payload);

  final String type;
  final Object? payload;
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
