import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../core/auth_session.dart';
import '../core/xy_exception.dart';
import 'json_utils.dart';
import 'message_forwarding.dart';
import 'models.dart';
import 'note_message.dart';
import 'xy_api_client.dart';

typedef ForwardMessageCacheWriter =
    Future<void> Function(SessionRef session, Iterable<ChatMessage> messages);

class MessageForwardingService {
  MessageForwardingService({
    required XYApiClient api,
    required Uuid uuid,
    required DateTime Function() now,
    required ForwardMessageCacheWriter cacheMessages,
  }) : _api = api,
       _uuid = uuid,
       _now = now,
       _cacheMessages = cacheMessages;

  final XYApiClient _api;
  final Uuid _uuid;
  final DateTime Function() _now;
  final ForwardMessageCacheWriter _cacheMessages;

  AuthSession get session => _api.session;

  Future<List<ChatMessage>> forwardMessages(
    List<ChatMessage> sourceMessages,
    List<ChatThread> targetThreads,
  ) async {
    final sources = sourceMessages
        .where((message) => !message.isRevoked && message.content.isNotEmpty)
        .toList(growable: false);
    final targets = _uniqueForwardTargets(targetThreads);
    if (sources.isEmpty) {
      throw ArgumentError.value(sourceMessages, 'sourceMessages', '转发内容为空');
    }
    if (targets.isEmpty) {
      throw ArgumentError.value(targetThreads, 'targetThreads', '请至少选择一个会话');
    }

    if (sources.length == 1) {
      return _forwardSingleMessage(sources.single, targets);
    }

    final forwarded = <ChatMessage>[];
    final regularMessages = <ChatMessage>[];
    for (final source in sources) {
      if (source.kind.isNote) {
        forwarded.addAll(await _forwardSingleMessage(source, targets));
      } else {
        regularMessages.add(source);
      }
    }
    if (regularMessages.isNotEmpty) {
      forwarded.addAll(await _forwardBatchMessages(regularMessages, targets));
    }
    return forwarded;
  }

  Future<List<ChatMessage>> _forwardSingleMessage(
    ChatMessage source,
    List<ChatThread> targets,
  ) async {
    if (source.kind.isNote) {
      final forwarded = <ChatMessage>[];
      for (final target in targets) {
        forwarded.addAll(await _forwardSingleNoteMessage(source, target));
      }
      return forwarded;
    }

    final tokensBySession = <String, String>{};
    final optimisticByToken = <String, ChatMessage>{};
    final requestTargets = <SingleForwardTarget>[];
    final nowMillis = _now().millisecondsSinceEpoch;
    for (var index = 0; index < targets.length; index += 1) {
      final target = targets[index];
      final token = _uuid.v4();
      tokensBySession[target.session.storageKey] = token;
      optimisticByToken[token] = _optimisticForwardedMessage(
        source: source,
        target: target.session,
        token: token,
        createdTime: nowMillis + index,
      );
      requestTargets.add(
        SingleForwardTarget(session: target.session, token: token),
      );
    }

    final response = await _api.forwardSingleMessage(
      SingleForwardRequest(
        message: ForwardMessagePayload(
          msgType: source.typeName,
          msgContent: source.content,
        ),
        sessions: requestTargets,
      ),
    );
    final sent = _resolveSingleForwardResults(
      response,
      optimisticByToken: optimisticByToken,
      tokensBySession: tokensBySession,
      targets: targets,
    );
    await _cacheForwardedMessages(sent);
    return sent;
  }

  Future<List<ChatMessage>> _forwardSingleNoteMessage(
    ChatMessage source,
    ChatThread target,
  ) async {
    final token = _uuid.v4();
    final clonedContent = await _cloneForwardedNoteContent(
      source,
      target.session,
    );
    final optimistic = _optimisticForwardedMessage(
      source: source,
      target: target.session,
      token: token,
      content: clonedContent,
      createdTime: _now().millisecondsSinceEpoch,
    );
    final response = await _api.forwardSingleMessage(
      SingleForwardRequest(
        message: ForwardMessagePayload(
          msgType: source.typeName,
          msgContent: clonedContent,
        ),
        sessions: [SingleForwardTarget(session: target.session, token: token)],
      ),
    );
    final sent = _resolveSingleForwardResults(
      response,
      optimisticByToken: {token: optimistic},
      tokensBySession: {target.session.storageKey: token},
      targets: [target],
    );
    await _cacheForwardedMessages(sent);
    return sent;
  }

  Future<List<ChatMessage>> _forwardBatchMessages(
    List<ChatMessage> sources,
    List<ChatThread> targets,
  ) async {
    final firstTargetType = targets.first.session.type;
    final requestMessages = sources
        .map(
          (source) => ForwardMessagePayload.fromMessage(
            source,
            targetType: firstTargetType,
          ),
        )
        .toList(growable: false);
    final targetRequests = <BatchForwardTarget>[];
    final optimisticByToken = <String, ChatMessage>{};
    final nowMillis = _now().millisecondsSinceEpoch;
    var createdOffset = 0;
    for (final target in targets) {
      final tokens = <String>[];
      for (final source in sources) {
        final token = _uuid.v4();
        tokens.add(token);
        optimisticByToken[token] = _optimisticForwardedMessage(
          source: source,
          target: target.session,
          token: token,
          createdTime: nowMillis + createdOffset,
        );
        createdOffset += 1;
      }
      targetRequests.add(
        BatchForwardTarget(session: target.session, tokens: tokens),
      );
    }

    final response = await _api.forwardMessages(
      BatchForwardRequest(messages: requestMessages, sessions: targetRequests),
    );
    final failed = response.failureTokens.toSet();
    final sent = optimisticByToken.entries
        .where((entry) => !failed.contains(entry.key))
        .map((entry) => entry.value)
        .toList(growable: false);
    if (sent.isEmpty) {
      throw const XYApiException('转发失败');
    }
    await _cacheForwardedMessages(sent);
    return sent;
  }

  List<ChatThread> _uniqueForwardTargets(List<ChatThread> threads) {
    final byKey = <String, ChatThread>{};
    for (final thread in threads) {
      if (thread.session.id <= 0) continue;
      byKey.putIfAbsent(thread.session.storageKey, () => thread);
    }
    return byKey.values.toList(growable: false);
  }

  List<ChatMessage> _resolveSingleForwardResults(
    SingleForwardResponse response, {
    required Map<String, ChatMessage> optimisticByToken,
    required Map<String, String> tokensBySession,
    required List<ChatThread> targets,
  }) {
    if (response.results.isEmpty) {
      return optimisticByToken.values.toList(growable: false);
    }

    final targetByToken = <String, SessionRef>{};
    for (final target in targets) {
      final token = tokensBySession[target.session.storageKey];
      if (token == null) continue;
      targetByToken[token] = target.session;
    }

    final sent = <ChatMessage>[];
    final errors = <String>[];
    for (final result in response.results) {
      if (!result.success) {
        final message = result.errMessage.trim();
        if (message.isNotEmpty) errors.add(message);
        continue;
      }
      final optimistic = optimisticByToken[result.token];
      final target = targetByToken[result.token];
      final serverMessage = result.message;
      if (serverMessage == null) {
        if (optimistic != null) sent.add(optimistic);
        continue;
      }
      sent.add(
        target == null
            ? serverMessage
            : serverMessage.copyWith(
                sessionId: target.id,
                toId: target.id,
                sessionType: target.type,
                token: serverMessage.token.isEmpty
                    ? result.token
                    : serverMessage.token,
              ),
      );
    }
    if (sent.isEmpty) {
      throw XYApiException(errors.isEmpty ? '转发失败' : errors.join('\n'));
    }
    return sent;
  }

  ChatMessage _optimisticForwardedMessage({
    required ChatMessage source,
    required SessionRef target,
    required String token,
    required int createdTime,
    String? content,
  }) {
    final typeName = convertForwardMessageType(source.typeName, target.type);
    return ChatMessage(
      fromId: session.userId,
      sessionId: target.id,
      toId: target.id,
      sessionType: target.type,
      token: token,
      msgId: 0,
      kind: MessageKind.fromWire(typeName),
      typeName: typeName,
      content: content ?? source.content,
      createdTime: createdTime,
      status: 'OK',
      extend: source.extend,
      sendTime: createdTime,
      flag: 0,
      read: false,
    );
  }

  Future<String> _cloneForwardedNoteContent(
    ChatMessage source,
    SessionRef target,
  ) async {
    final original = _noteContentFromMessage(source);
    if (original.noteId <= 0) {
      throw const XYApiException('笔记 ID 无效，无法转发');
    }
    final previewUrl = original.previewUrl.trim();
    if (previewUrl.isEmpty) {
      throw const XYApiException('笔记预览图为空，无法转发');
    }

    final previewBytes = await _api.downloadBytes(previewUrl);
    final copiedPreviewUrl = await _api.uploadFile(
      fileName: _forwardedNotePreviewFileName(previewUrl),
      bytes: previewBytes,
    );
    final nowMillis = _now().millisecondsSinceEpoch;
    final noteId = await _api.createNote(
      NoteCreateRequest(
        sourceId: 0,
        aiChatId: 0,
        url: '',
        version: nowMillis,
        imageUrl: copiedPreviewUrl,
        extend: _forwardedNoteExtend(original),
        sessionType: target.type.wireName,
        toId: target.id.toString(),
        isUpdate: false,
        forwardNoteId: original.noteId,
      ),
    );

    return NoteMessageContent(
      localUrl: '',
      serverUrl: copiedPreviewUrl,
      width: original.width,
      height: original.height,
      noteId: noteId,
      shared: original.shared,
      success: original.success,
      filePath: original.filePath,
      msgIds: original.msgIds,
    ).encode();
  }

  NoteMessageContent _noteContentFromMessage(ChatMessage source) {
    try {
      return NoteMessageContent.fromJson(asObject(jsonDecode(source.content)));
    } catch (_) {
      throw const XYApiException('笔记消息内容格式不正确');
    }
  }

  String _forwardedNoteExtend(NoteMessageContent note) {
    final width = note.width > 0 ? note.width : 1200;
    final height = note.height > 0 ? note.height : 2000;
    return jsonEncode({
      'mDensity': 1.0,
      'screenWidth': width,
      'screenHeight': height,
      'leftMargin': 0,
      'topMargin': 0,
      'width': width,
      'height': height,
    });
  }

  String _forwardedNotePreviewFileName(String previewUrl) {
    final uri = Uri.tryParse(previewUrl);
    final name = uri == null || uri.pathSegments.isEmpty
        ? ''
        : uri.pathSegments.last.trim();
    if (name.isNotEmpty && name.contains('.')) return name;
    return '${_now().millisecondsSinceEpoch}_forward_note.png';
  }

  Future<void> _cacheForwardedMessages(List<ChatMessage> messages) async {
    if (messages.isEmpty) return;
    final bySession = <SessionRef, List<ChatMessage>>{};
    for (final message in messages) {
      bySession.putIfAbsent(message.session, () => []).add(message);
    }
    for (final entry in bySession.entries) {
      await _cacheMessages(entry.key, entry.value);
    }
  }
}
