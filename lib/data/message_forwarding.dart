import 'json_utils.dart';
import 'models.dart';

class ForwardMessagePayload {
  const ForwardMessagePayload({
    required this.msgType,
    required this.msgContent,
  });

  factory ForwardMessagePayload.fromMessage(
    ChatMessage message, {
    required SessionType targetType,
  }) {
    return ForwardMessagePayload(
      msgType: convertForwardMessageType(message.typeName, targetType),
      msgContent: message.content,
    );
  }

  final String msgType;
  final String msgContent;

  Map<String, Object?> toJson() {
    return {'msgType': msgType, 'msgContent': msgContent};
  }

  Map<String, Object?> toSingleJson() {
    return {'msgContent': msgContent, 'msgType': msgType};
  }
}

class BatchForwardTarget {
  const BatchForwardTarget({
    required this.session,
    required this.tokens,
    this.updateSession = true,
  });

  final SessionRef session;
  final List<String> tokens;
  final bool updateSession;

  Map<String, Object?> toJson() {
    return {
      'sessionType': session.type.wireName,
      'sessionId': session.id,
      'token': tokens,
      'updateSession': updateSession,
    };
  }
}

class BatchForwardRequest {
  const BatchForwardRequest({required this.messages, required this.sessions});

  final List<ForwardMessagePayload> messages;
  final List<BatchForwardTarget> sessions;

  Map<String, Object?> toJson() {
    return {
      'messages': messages.map((message) => message.toJson()).toList(),
      'sessions': sessions.map((target) => target.toJson()).toList(),
    };
  }
}

class BatchForwardResponse {
  const BatchForwardResponse({this.failureTokens = const []});

  final List<String> failureTokens;

  factory BatchForwardResponse.fromJsonValue(Object? value) {
    if (value == null) return const BatchForwardResponse();
    final json = asObject(value);
    return BatchForwardResponse(
      failureTokens: asList(json['failureTokens'], asString),
    );
  }
}

class SingleForwardTarget {
  const SingleForwardTarget({
    required this.session,
    required this.token,
    this.createNoticeGroup = false,
  });

  final SessionRef session;
  final String token;
  final bool createNoticeGroup;

  Map<String, Object?> toJson() {
    return {
      'sessionType': session.type.wireName,
      'sessionId': session.id.toString(),
      'createNoticeGroup': createNoticeGroup,
      'token': token,
    };
  }
}

class SingleForwardRequest {
  const SingleForwardRequest({
    required this.message,
    required this.sessions,
    this.noticeGroup,
    this.async = false,
  });

  final ForwardMessagePayload message;
  final List<SingleForwardTarget> sessions;
  final Map<String, Object?>? noticeGroup;
  final bool async;

  Map<String, Object?> toJson() {
    return {
      'messages': message.toSingleJson(),
      'sessions': sessions.map((target) => target.toJson()).toList(),
      'noticeGroup': noticeGroup,
      'async': async,
    };
  }
}

class SingleForwardResponse {
  const SingleForwardResponse({this.results = const []});

  final List<SingleForwardResult> results;

  factory SingleForwardResponse.fromJsonValue(Object? value) {
    if (value == null) return const SingleForwardResponse();
    final json = asObject(value);
    return SingleForwardResponse(
      results: asList(
        json['responses'],
        (item) => SingleForwardResult.fromJson(asObject(item)),
      ),
    );
  }
}

class SingleForwardResult {
  const SingleForwardResult({
    required this.errMessage,
    required this.success,
    required this.token,
    required this.message,
  });

  final String errMessage;
  final bool success;
  final String token;
  final ChatMessage? message;

  factory SingleForwardResult.fromJson(Map<String, Object?> json) {
    final messageJson = asObject(json['message']);
    return SingleForwardResult(
      errMessage: asString(json['errMessage']),
      success: asBool(json['success']),
      token: asString(json['token']),
      message: messageJson.isEmpty ? null : ChatMessage.fromJson(messageJson),
    );
  }
}

String convertForwardMessageType(String sourceType, SessionType targetType) {
  final normalized = sourceType.trim().toUpperCase();
  if (targetType == SessionType.group) {
    if (normalized.contains('IMAGE')) return MessageKind.groupImage.wireName;
    if (normalized.contains('APP')) return 'GROUP_APP';
    if (normalized.contains('NOTE')) return MessageKind.groupNote.wireName;
    if (normalized.contains('FILE')) return MessageKind.groupFile.wireName;
    if (normalized.contains('RES')) return MessageKind.groupRes.wireName;
    if (normalized.contains('VIDEO')) return MessageKind.groupVideo.wireName;
    if (normalized.contains('QUESTIONNAIRE_INVESTIGATION')) {
      return 'GROUP_QUESTIONNAIRE_INVESTIGATION';
    }
    if (normalized.contains('HISTORY')) return 'GROUP_HISTORY_MESSAGE';
    return MessageKind.groupText.wireName;
  }

  if (normalized.contains('IMAGE')) return MessageKind.singleImage.wireName;
  if (normalized.contains('APP')) return 'SINGLE_APP';
  if (normalized.contains('NOTE')) return MessageKind.singleNote.wireName;
  if (normalized.contains('FILE')) return MessageKind.singleFile.wireName;
  if (normalized.contains('RES')) return MessageKind.singleRes.wireName;
  if (normalized.contains('VIDEO')) return MessageKind.singleVideo.wireName;
  if (normalized.contains('HISTORY')) return 'SINGLE_HISTORY_MESSAGE';
  return MessageKind.singleText.wireName;
}
