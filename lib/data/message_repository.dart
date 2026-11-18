import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../core/app_logger.dart';
import '../core/auth_session.dart';
import '../core/xy_constants.dart';
import 'chat_history_page.dart';
import 'full_message_cache.dart';
import 'local/message_cache_store.dart';
import 'message_forwarding_service.dart';
import 'models.dart';
import 'note_message.dart';
import 'note_strokes.dart';
import 'read_receipts.dart';
import 'upload_file_source.dart';
import 'video_thumbnail_generator.dart';
import 'xy_api_client.dart';

/// 会话消息的读取、分页、缓存、发送、转发、撤回与全量缓存。
class MessageRepository {
  MessageRepository(
    this._api, {
    MessageCacheStore? messageCache,
    Uuid? uuid,
    DateTime Function()? now,
  }) : _messageCache = messageCache,
       _uuid = uuid ?? const Uuid(),
       _now = now ?? DateTime.now;

  final XYApiClient _api;
  final MessageCacheStore? _messageCache;
  final Uuid _uuid;
  final DateTime Function() _now;

  AuthSession get session => _api.session;

  Future<List<ChatMessage>> getLatestMessages(
    SessionRef session, {
    int count = 50,
  }) async {
    final messages = await _api.getChatHistory(
      session,
      msgIdBegin: -1,
      msgCount: count,
    );
    await _cacheMessages(session, messages);
    return messages;
  }

  Future<List<ChatMessage>> getCachedRecentMessages(
    SessionRef session, {
    int count = 80,
  }) {
    final cache = _messageCache;
    if (cache == null) return Future.value(const []);
    return cache.getRecentMessages(
      accountUserId: this.session.userId,
      session: session,
      limit: count,
    );
  }

  Future<ChatHistoryPage> getOlderMessages(
    SessionRef session, {
    required int beforeMsgId,
    int count = 50,
  }) async {
    final messages = await _api.getChatHistory(
      session,
      msgIdBegin: beforeMsgId,
      msgCount: count,
    );
    await _cacheMessages(
      session,
      messages,
      reachedHistoryStart: messages.length < count,
    );
    return ChatHistoryPage(
      messages: messages,
      reachedHistoryStart: messages.length < count,
    );
  }

  Future<ChatHistoryPage> getCachedOlderMessages(
    SessionRef session, {
    required int beforeMsgId,
    int count = 50,
  }) async {
    final cache = _messageCache;
    if (cache == null) return ChatHistoryPage.empty;
    final fullyCached = await cache.isSessionFullyCached(
      accountUserId: this.session.userId,
      session: session,
    );
    if (!fullyCached) return ChatHistoryPage.empty;
    final messages = await cache.getMessagesBefore(
      accountUserId: this.session.userId,
      session: session,
      beforeMsgId: beforeMsgId,
      limit: count,
    );
    return ChatHistoryPage(
      messages: messages,
      reachedHistoryStart: messages.length < count,
    );
  }

  Future<ChatHistoryPage> getAvailableCachedOlderMessages(
    SessionRef session, {
    required int beforeMsgId,
    int count = 50,
  }) async {
    final cache = _messageCache;
    if (cache == null) return ChatHistoryPage.empty;
    final messages = await cache.getMessagesBefore(
      accountUserId: this.session.userId,
      session: session,
      beforeMsgId: beforeMsgId,
      limit: count,
    );
    return ChatHistoryPage(
      messages: messages,
      reachedHistoryStart: messages.length < count,
    );
  }

  Future<ChatMessage?> findCachedMessageOnDate(
    SessionRef session, {
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) {
    final cache = _messageCache;
    if (cache == null) return Future.value(null);
    return cache.firstMessageOnDate(
      accountUserId: this.session.userId,
      session: session,
      date: date,
      payloadTypes: payloadTypes,
    );
  }

  Future<ChatMessage?> findNearestCachedMessageToDate(
    SessionRef session, {
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) {
    final cache = _messageCache;
    if (cache == null) return Future.value(null);
    return cache.nearestMessageToDate(
      accountUserId: this.session.userId,
      session: session,
      date: date,
      payloadTypes: payloadTypes,
    );
  }

  Future<List<ChatMessage>> searchCachedMessages(
    SessionRef session, {
    required String query,
    Set<ChatMessagePayloadType>? payloadTypes,
    int limit = 200,
  }) {
    final cache = _messageCache;
    if (cache == null) return Future.value(const []);
    return cache.searchMessages(
      accountUserId: this.session.userId,
      session: session,
      queryText: query,
      payloadTypes: payloadTypes,
      limit: limit,
    );
  }

  Future<ChatMessage> sendTextMessage(
    SessionRef session, {
    required String content,
    String? quote,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(content, 'content', '消息内容不能为空');
    }

    final request = ChatMessageSendRequest.text(
      session: session,
      content: trimmed,
      token: _uuid.v4(),
      createTime: _now().millisecondsSinceEpoch,
      quote: quote,
    );
    final sent = await _api.sendMessage(session, request);
    await _cacheMessages(session, [sent]);
    return sent;
  }

  Future<ChatMessage> sendImageMessage(
    SessionRef session, {
    required String fileName,
    required List<int> bytes,
    required int width,
    required int height,
    UploadProgressCallback? onUploadProgress,
  }) async {
    final serverUrl = await uploadFile(
      fileName: fileName,
      bytes: bytes,
      onProgress: (progress) =>
          onUploadProgress?.call(progress.copyWith(label: '正在上传图片')),
    );
    final request = ChatMessageSendRequest.image(
      session: session,
      serverUrl: serverUrl,
      width: width,
      height: height,
      token: _uuid.v4(),
      createTime: _now().millisecondsSinceEpoch,
    );
    final sent = await _api.sendMessage(session, request);
    await _cacheMessages(session, [sent]);
    return sent;
  }

  Future<ChatMessage> sendVideoMessage(
    SessionRef session, {
    required String fileName,
    String? path,
    List<int>? bytes,
    required GeneratedVideoThumbnail thumbnail,
    UploadProgressCallback? onUploadProgress,
  }) async {
    final source = uploadFileSourceFromPicker(
      fileName: fileName,
      path: path,
      bytes: bytes,
    );
    final localPath = path?.trim();
    if (localPath == null || localPath.isEmpty) {
      throw const VideoThumbnailException('当前平台未返回视频路径，无法生成缩略图');
    }
    final fileSize = await source.length();
    if (thumbnail.bytes.isEmpty) {
      throw const VideoThumbnailException('视频缩略图生成失败，请重试或选择其他视频');
    }
    final totalUploadBytes = thumbnail.bytes.length + fileSize;
    AppLogger.media(
      'Uploading video thumbnail file=${thumbnail.fileName} '
      'bytes=${thumbnail.bytes.length}',
    );
    final thumbServerPath = await uploadFile(
      fileName: thumbnail.fileName,
      bytes: thumbnail.bytes,
      onProgress: (progress) => onUploadProgress?.call(
        UploadProgress(
          sentBytes: progress.sentBytes,
          totalBytes: totalUploadBytes,
          label: '正在上传视频封面',
        ),
      ),
    );
    AppLogger.media('Video thumbnail uploaded url=$thumbServerPath');
    final serverUrl = await uploadFileSource(
      source,
      onProgress: (progress) => onUploadProgress?.call(
        UploadProgress(
          sentBytes: thumbnail.bytes.length + progress.sentBytes,
          totalBytes: totalUploadBytes,
          label: '正在上传视频',
        ),
      ),
    );
    final request = ChatMessageSendRequest.video(
      session: session,
      serverUrl: serverUrl,
      fileSize: fileSize,
      token: _uuid.v4(),
      createTime: _now().millisecondsSinceEpoch,
      localUrl: localPath,
      thumbServerPath: thumbServerPath,
    );
    onUploadProgress?.call(
      UploadProgress(
        sentBytes: totalUploadBytes,
        totalBytes: totalUploadBytes,
        label: '正在发送视频消息',
      ),
    );
    AppLogger.media('Video uploaded, sending video message metadata');
    final sent = await _api.sendMessage(
      session,
      request,
      timeout: XYConstants.mediaMessageSendTimeout,
    );
    await _cacheMessages(session, [sent]);
    return sent;
  }

  Future<ChatMessage> sendNoteMessage(
    SessionRef session, {
    required NoteMessageDraft draft,
    UploadProgressCallback? onUploadProgress,
  }) async {
    if (draft.previewBytes.isEmpty) {
      throw ArgumentError.value(draft.previewBytes, 'previewBytes', '笔记预览为空');
    }

    final strokeText = draft.hasStrokes
        ? _normalizeNoteStrokesForUpload(draft.strokesJson)
        : '';
    final strokesBytes = strokeText.isNotEmpty
        ? utf8.encode(strokeText)
        : const <int>[];
    final backgroundBytes = draft.hasBackground
        ? List<int>.of(draft.backgroundBytes)
        : const <int>[];
    final totalUploadBytes =
        strokesBytes.length +
        backgroundBytes.length +
        draft.previewBytes.length;
    var uploadedBeforePreview = 0;

    var strokesUrl = '';
    if (strokesBytes.isNotEmpty) {
      strokesUrl = await uploadFile(
        fileName: _noteStrokesFileName(),
        bytes: strokesBytes,
        onProgress: (progress) => onUploadProgress?.call(
          UploadProgress(
            sentBytes: progress.sentBytes,
            totalBytes: totalUploadBytes,
            label: '正在上传笔迹',
          ),
        ),
      );
      uploadedBeforePreview = strokesBytes.length;
    }

    var backgroundUrl = '';
    if (backgroundBytes.isNotEmpty) {
      backgroundUrl = await uploadFile(
        fileName: _noteBackgroundFileName(draft.backgroundFileName),
        bytes: backgroundBytes,
        onProgress: (progress) => onUploadProgress?.call(
          UploadProgress(
            sentBytes: uploadedBeforePreview + progress.sentBytes,
            totalBytes: totalUploadBytes,
            label: '正在上传笔记背景',
          ),
        ),
      );
      uploadedBeforePreview += backgroundBytes.length;
    }

    final previewUrl = await uploadFile(
      fileName: draft.previewFileName,
      bytes: draft.previewBytes,
      onProgress: (progress) => onUploadProgress?.call(
        UploadProgress(
          sentBytes: uploadedBeforePreview + progress.sentBytes,
          totalBytes: totalUploadBytes == 0
              ? draft.previewBytes.length
              : totalUploadBytes,
          label: '正在上传笔记预览',
        ),
      ),
    );

    final nowMillis = _now().millisecondsSinceEpoch;
    onUploadProgress?.call(
      UploadProgress(
        sentBytes: totalUploadBytes,
        totalBytes: totalUploadBytes,
        label: '正在创建笔记',
      ),
    );
    final noteId = await _api.createNote(
      NoteCreateRequest(
        sourceId: 0,
        aiChatId: 0,
        url: strokesUrl,
        version: nowMillis,
        imageUrl: backgroundUrl,
        extend: draft.extendJson,
        sessionType: session.type.wireName,
        toId: session.id.toString(),
        isUpdate: false,
      ),
    );

    final request = ChatMessageSendRequest.note(
      session: session,
      serverUrl: previewUrl,
      width: draft.width,
      height: draft.height,
      noteId: noteId,
      token: _uuid.v4(),
      createTime: nowMillis,
      shared: draft.shared,
    );
    onUploadProgress?.call(
      UploadProgress(
        sentBytes: totalUploadBytes,
        totalBytes: totalUploadBytes,
        label: '正在发送笔记消息',
      ),
    );
    final sent = await _api.sendMessage(session, request);
    await _cacheMessages(session, [sent]);
    return sent;
  }

  Future<List<ChatMessage>> forwardMessages(
    List<ChatMessage> sourceMessages,
    List<ChatThread> targetThreads,
  ) {
    return MessageForwardingService(
      api: _api,
      uuid: _uuid,
      now: _now,
      cacheMessages: (session, messages) => _cacheMessages(session, messages),
    ).forwardMessages(sourceMessages, targetThreads);
  }

  Future<ChatMessage> revokeMessage(
    SessionRef session,
    ChatMessage message,
  ) async {
    await _api.revokeMessage(session, message);
    final updated = message.revokedBy(this.session.userId, now: _now());
    await _cacheMessages(session, [updated]);
    return updated;
  }

  Future<String> uploadFile({
    required String fileName,
    required List<int> bytes,
    UploadProgressCallback? onProgress,
  }) {
    return _api.uploadFile(
      fileName: fileName,
      bytes: bytes,
      onProgress: onProgress,
    );
  }

  Future<String> uploadFileSource(
    UploadFileSource source, {
    UploadProgressCallback? onProgress,
  }) {
    return _api.uploadFileSource(source, onProgress: onProgress);
  }

  Future<MessageReadStatus> checkMessageReadStatus(
    SessionRef session, {
    Iterable<VoiceReadProbe> voiceMessages = const [],
  }) {
    return _api.checkMessageReadStatus(session, voiceMessages: voiceMessages);
  }

  Future<GroupMembersAcks> getGroupMembersAcks(SessionRef session) {
    return _api.getGroupMembersAcks(session);
  }

  Future<void> confirmReadMessages(
    SessionRef session, {
    required int maxMsgId,
  }) {
    return _api.confirmReadMessages(session, maxMsgId: maxMsgId);
  }

  Future<FullMessageCacheResult> cacheAllMessageMetadata({
    required Iterable<ChatThread> threads,
    FullMessageCacheOptions options = const FullMessageCacheOptions(),
    FullMessageCacheCancelToken? cancelToken,
    FullMessageCacheProgressCallback? onProgress,
  }) async {
    final cache = _messageCache;
    if (cache == null) {
      throw StateError('消息缓存不可用');
    }

    final sessions = _uniqueThreads(
      threads,
    ).where((thread) => thread.session.id > 0).toList(growable: false);
    final pageSize = options.effectivePageSize;
    final requestDelay = options.effectiveRequestDelay;
    var completedSessions = 0;
    var totalMessages = 0;

    void report(FullMessageCacheProgress progress) {
      onProgress?.call(progress);
    }

    report(
      FullMessageCacheProgress(
        phase: FullMessageCachePhase.running,
        totalSessions: sessions.length,
        completedSessions: 0,
        totalMessages: 0,
      ),
    );

    for (final thread in sessions) {
      if (cancelToken?.isCancelled == true) break;

      var cursor = -1;
      var sessionMessages = 0;
      var lastPageMessages = 0;
      final seenCursors = <int>{};

      report(
        FullMessageCacheProgress(
          phase: FullMessageCachePhase.running,
          totalSessions: sessions.length,
          completedSessions: completedSessions,
          totalMessages: totalMessages,
          currentSession: thread.session,
          currentTitle: thread.title,
        ),
      );

      while (cancelToken?.isCancelled != true) {
        final page = await _api.getChatHistory(
          thread.session,
          msgIdBegin: cursor,
          msgCount: pageSize,
        );
        lastPageMessages = page.length;
        sessionMessages += page.length;
        totalMessages += page.length;

        final nextCursor = _nextHistoryCursor(page);
        final reachedHistoryStart =
            page.length < pageSize ||
            nextCursor == null ||
            nextCursor == cursor ||
            !seenCursors.add(nextCursor);

        await cache.upsertMessages(
          accountUserId: session.userId,
          session: thread.session,
          messages: page,
          reachedHistoryStart: reachedHistoryStart,
        );

        report(
          FullMessageCacheProgress(
            phase: FullMessageCachePhase.running,
            totalSessions: sessions.length,
            completedSessions: completedSessions,
            totalMessages: totalMessages,
            currentSession: thread.session,
            currentTitle: thread.title,
            currentSessionMessages: sessionMessages,
            lastPageMessages: lastPageMessages,
          ),
        );

        if (reachedHistoryStart) break;
        cursor = nextCursor;
        if (requestDelay > Duration.zero) {
          await Future<void>.delayed(requestDelay);
        }
      }

      if (cancelToken?.isCancelled == true) break;
      completedSessions += 1;
      report(
        FullMessageCacheProgress(
          phase: FullMessageCachePhase.running,
          totalSessions: sessions.length,
          completedSessions: completedSessions,
          totalMessages: totalMessages,
          currentSession: thread.session,
          currentTitle: thread.title,
          currentSessionMessages: sessionMessages,
          lastPageMessages: lastPageMessages,
        ),
      );
      if (requestDelay > Duration.zero && completedSessions < sessions.length) {
        await Future<void>.delayed(requestDelay);
      }
    }

    final cancelled = cancelToken?.isCancelled == true;
    report(
      FullMessageCacheProgress(
        phase: cancelled
            ? FullMessageCachePhase.cancelled
            : FullMessageCachePhase.completed,
        totalSessions: sessions.length,
        completedSessions: completedSessions,
        totalMessages: totalMessages,
      ),
    );
    return FullMessageCacheResult(
      totalSessions: sessions.length,
      completedSessions: completedSessions,
      totalMessages: totalMessages,
      cancelled: cancelled,
    );
  }

  Future<void> _cacheMessages(
    SessionRef session,
    Iterable<ChatMessage> messages, {
    bool reachedHistoryStart = false,
  }) async {
    final cache = _messageCache;
    if (cache == null) return;
    await cache.upsertMessages(
      accountUserId: this.session.userId,
      session: session,
      messages: messages,
      reachedHistoryStart: reachedHistoryStart,
    );
  }

  List<ChatThread> _uniqueThreads(Iterable<ChatThread> threads) {
    final byKey = <String, ChatThread>{};
    for (final thread in threads) {
      byKey.putIfAbsent(thread.session.storageKey, () => thread);
    }
    return byKey.values.toList(growable: false);
  }

  int? _nextHistoryCursor(List<ChatMessage> page) {
    int? cursor;
    for (final message in page) {
      final msgId = message.msgId;
      if (msgId <= 0) continue;
      if (cursor == null || msgId < cursor) cursor = msgId;
    }
    return cursor;
  }

  String _noteStrokesFileName() {
    return '${_now().millisecondsSinceEpoch}_note_strokes.txt';
  }

  String _normalizeNoteStrokesForUpload(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    if (NoteStrokeDocument.looksLikeXyFormat(trimmed)) return trimmed;
    return NoteStrokeDocument.tryParse(trimmed)?.encodeXy() ?? trimmed;
  }

  String _noteBackgroundFileName(String originalName) {
    final trimmed = originalName.trim();
    if (trimmed.isEmpty) {
      return '${_now().millisecondsSinceEpoch}_note_background.png';
    }
    return trimmed;
  }
}
