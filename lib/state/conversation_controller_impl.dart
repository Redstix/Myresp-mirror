import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/app_logger.dart';
import '../core/xy_constants.dart';
import '../core/xy_exception.dart';
import '../data/chat_repository.dart';
import '../data/models.dart';
import '../data/note_message.dart';
import '../data/note_strokes.dart';
import '../data/read_receipts.dart';
import '../data/upload_progress.dart';
import '../data/user_token_client.dart';
import '../data/video_thumbnail_generator.dart';
import 'conversation_controller.dart';
import 'conversation_host.dart';

/// 会话领域的真实控制器：消息加载/分页/发送/转发/撤回/搜索、已读回执、
/// 发送者资料补全与置顶/免打扰。共享的选中上下文与线程/目录修改通过
/// [ConversationHost] 交由宿主（当前为 [AppController]）。
class ConversationControllerImpl extends ChangeNotifier
    implements ConversationController {
  ConversationControllerImpl({required ConversationHost host}) : _host = host;

  final ConversationHost _host;

  @override
  final List<ChatMessage> messages = [];
  final Set<String> _messageKeys = {};
  int _messagesVersion = 0;
  var _oldestContiguousHistoryMsgId = 0;
  var _sparseCacheBeforeMsgId = 0;
  var _usingSparseCacheFallback = false;

  LoadStatus messagesStatus = LoadStatus.idle;
  String? messagesError;
  LoadStatus uploadStatus = LoadStatus.idle;
  String? uploadMessage;
  UploadProgress? uploadProgress;
  LoadStatus sendStatus = LoadStatus.idle;
  String? sendError;
  LoadStatus threadSettingsStatus = LoadStatus.idle;
  String? threadSettingsError;

  final Map<String, MessageReadStatus> _messageReadStatusBySession = {};
  final Map<String, Map<int, int>> _groupMemberMaxReadMsgIdsBySession = {};
  final Set<String> _readReceiptLoadedSessions = {};
  final Set<String> _readReceiptRequests = {};
  final Set<String> _pendingReadAckSessions = {};
  final Map<String, int> _openedUnreadCounts = {};
  final Set<int> _contactProfileLookupFailures = {};

  // --- Shared selection context (delegated to host) ---

  @override
  int get currentUserId => _host.currentUserId;

  @override
  ChatThread? get selectedThread => _host.selectedThread;

  @override
  List<ChatThread> get threads => _host.threads;

  @override
  Map<int, ContactProfile> get contactDirectory => _host.contactDirectory;

  @override
  GroupInfo? groupFor(SessionRef session) => _host.groupFor(session);

  @override
  int get messagesVersion => _messagesVersion;

  @override
  ConversationUiStatus get conversationStatus {
    return ConversationUiStatus(
      messagesStatus: messagesStatus,
      messagesError: messagesError,
      uploadStatus: uploadStatus,
      uploadMessage: uploadMessage,
      uploadProgress: uploadProgress,
      sendStatus: sendStatus,
      sendError: sendError,
      threadSettingsStatus: threadSettingsStatus,
      threadSettingsError: threadSettingsError,
    );
  }

  @override
  int openedUnreadCountFor(SessionRef session) {
    return _openedUnreadCounts[session.storageKey] ?? 0;
  }

  @override
  MessageReadReceipt? readReceiptFor(ChatMessage message) {
    final thread = selectedThread;
    if (thread == null) return null;
    final sessionKey = thread.session.storageKey;
    return MessageReadReceiptCalculator.resolve(
      message: message,
      currentUserId: currentUserId,
      selectedSession: thread.session,
      singleStatus: _messageReadStatusBySession[sessionKey],
      group: _host.groupFor(thread.session),
      groupMemberMaxReadMsgIds: _groupMemberMaxReadMsgIdsBySession[sessionKey],
      groupAcksLoaded: _readReceiptLoadedSessions.contains(sessionKey),
    );
  }

  // --- Thread-selection lifecycle (driven by AppController) ---

  /// 切换到某线程时重置会话视图状态（清空消息、错误，登记未读/待回执）。
  void onThreadSelected(ChatThread thread) {
    if (thread.unreadCount > 0) {
      _pendingReadAckSessions.add(thread.session.storageKey);
      _openedUnreadCounts[thread.session.storageKey] = thread.unreadCount;
      _markThreadReadLocally(thread.session);
    } else {
      _openedUnreadCounts.remove(thread.session.storageKey);
    }
    _clearMessages();
    messagesError = null;
    uploadMessage = null;
    uploadProgress = null;
    sendError = null;
    threadSettingsError = null;
    notifyListeners();
  }

  /// 账号切换/登出时清空会话状态（镜像原 _openJwtSession 的会话部分）。
  void reset() {
    _clearMessages();
    _contactProfileLookupFailures.clear();
    _clearReadReceiptState();
    messagesStatus = LoadStatus.idle;
    messagesError = null;
    uploadStatus = LoadStatus.idle;
    uploadMessage = null;
    uploadProgress = null;
    sendStatus = LoadStatus.idle;
    sendError = null;
    threadSettingsStatus = LoadStatus.idle;
    threadSettingsError = null;
    notifyListeners();
  }

  /// 清空当前会话消息（清缓存后刷新视图用）。
  void clearMessages() {
    _clearMessages();
    notifyListeners();
  }

  /// 实时事件触发时刷新某会话的已读回执（供宿主的实时协调调用）。
  Future<void> refreshReadReceipts(SessionRef session) =>
      _refreshReadReceipts(session);

  /// 启动数据刷新后，允许重试此前失败的发送者资料查询。
  void clearSenderProfileLookupFailures() {
    _contactProfileLookupFailures.clear();
  }

  Future<void> loadCachedMessages({int count = 80}) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null) return;

    final cached = await repository.getCachedRecentMessages(
      thread.session,
      count: count,
    );
    if (!_host.isCurrentSelection(thread.session, selectionVersion)) return;
    if (cached.isEmpty) return;
    _mergeMessages(cached);
    notifyListeners();
    await _resolveMissingSenderProfiles(cached);
  }

  @override
  Future<ChatMessage?> findCachedMessageOnDate({
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null) return null;

    final message = await repository.findCachedMessageOnDate(
      thread.session,
      date: date,
      payloadTypes: payloadTypes,
    );
    if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
      return null;
    }
    if (message == null) return null;
    _mergeMessages([message]);
    notifyListeners();
    await _resolveMissingSenderProfiles([message]);
    return message;
  }

  @override
  Future<ChatMessage?> findNearestCachedMessageToDate({
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null) return null;

    final message = await repository.findNearestCachedMessageToDate(
      thread.session,
      date: date,
      payloadTypes: payloadTypes,
    );
    if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
      return null;
    }
    if (message == null) return null;
    _mergeMessages([message]);
    notifyListeners();
    await _resolveMissingSenderProfiles([message]);
    return message;
  }

  @override
  Future<List<ChatMessage>> searchCachedMessages({
    required String query,
    Set<ChatMessagePayloadType>? payloadTypes,
    int limit = 200,
  }) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null) return const [];

    final found = await repository.searchCachedMessages(
      thread.session,
      query: query,
      payloadTypes: payloadTypes,
      limit: limit,
    );
    if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
      return const [];
    }
    if (found.isEmpty) return const [];
    _mergeMessages(found);
    notifyListeners();
    await _resolveMissingSenderProfiles(found);
    return found;
  }

  @override
  Future<void> loadLatestMessages({bool quiet = false}) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null) return;

    if (!quiet) {
      messagesStatus = messages.isEmpty
          ? LoadStatus.loading
          : LoadStatus.refreshing;
      messagesError = null;
      notifyListeners();
    }

    try {
      final latest = await repository.getLatestMessages(thread.session);
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) return;
      _mergeMessages(latest);
      _recordHistoryPage(latest);
      if (_pendingReadAckSessions.contains(thread.session.storageKey)) {
        await _confirmSelectedThreadRead(thread.session, latest);
        if (!_host.isCurrentSelection(thread.session, selectionVersion)) return;
      }
      messagesStatus = LoadStatus.idle;
      messagesError = null;
      notifyListeners();
      await _refreshReadReceipts(thread.session);
      await _resolveMissingSenderProfiles(latest);
    } catch (error) {
      if (!quiet &&
          _host.isCurrentSelection(thread.session, selectionVersion)) {
        messagesStatus = LoadStatus.failed;
        messagesError = _messageFrom(error);
        notifyListeners();
      }
    }
  }

  @override
  Future<OlderMessagesLoadResult> loadOlderMessages({
    bool quiet = false,
    int count = 50,
  }) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null || messages.isEmpty) {
      return OlderMessagesLoadResult.none;
    }
    final pageSize = count.clamp(1, XYConstants.maxChatHistoryPageSize).toInt();
    final beforeMsgId = _historyBeforeMsgId;
    if (beforeMsgId <= 0) return OlderMessagesLoadResult.none;

    if (!quiet) {
      messagesStatus = LoadStatus.refreshing;
      messagesError = null;
      notifyListeners();
    }

    if (_usingSparseCacheFallback) {
      return _loadSparseCachedOlder(
        repository: repository,
        thread: thread,
        selectionVersion: selectionVersion,
        beforeMsgId: _sparseCacheBeforeMsgId,
        count: pageSize,
        quiet: quiet,
      );
    }

    try {
      final cachedOlder = await repository.getCachedOlderMessages(
        thread.session,
        beforeMsgId: beforeMsgId,
        count: pageSize,
      );
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return OlderMessagesLoadResult.none;
      }
      if (cachedOlder.messages.isNotEmpty || cachedOlder.reachedHistoryStart) {
        final changed = _mergeMessages(cachedOlder.messages);
        _recordHistoryPage(cachedOlder.messages);
        if (!quiet) {
          messagesStatus = LoadStatus.idle;
          notifyListeners();
        }
        await _resolveMissingSenderProfiles(cachedOlder.messages);
        return OlderMessagesLoadResult(
          changed: changed,
          reachedHistoryStart: cachedOlder.reachedHistoryStart,
        );
      }

      final older = await repository.getOlderMessages(
        thread.session,
        beforeMsgId: beforeMsgId,
        count: pageSize,
      );
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return OlderMessagesLoadResult.none;
      }
      final changed = _mergeMessages(older.messages);
      _recordHistoryPage(older.messages);
      if (!quiet) {
        messagesStatus = LoadStatus.idle;
        notifyListeners();
        await _refreshReadReceipts(thread.session);
        await _resolveMissingSenderProfiles(older.messages);
      }
      return OlderMessagesLoadResult(
        changed: changed,
        reachedHistoryStart: older.reachedHistoryStart,
      );
    } catch (error) {
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return OlderMessagesLoadResult.none;
      }
      final fallback = await repository.getAvailableCachedOlderMessages(
        thread.session,
        beforeMsgId: beforeMsgId,
        count: pageSize,
      );
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return OlderMessagesLoadResult.none;
      }
      if (fallback.messages.isNotEmpty) {
        _usingSparseCacheFallback = true;
        _sparseCacheBeforeMsgId = _minimumMessageId(fallback.messages);
        final changed = _mergeMessages(fallback.messages);
        messagesStatus = LoadStatus.idle;
        messagesError = null;
        notifyListeners();
        await _resolveMissingSenderProfiles(fallback.messages);
        return OlderMessagesLoadResult(
          changed: changed,
          reachedHistoryStart: fallback.reachedHistoryStart,
        );
      }
      messagesStatus = LoadStatus.failed;
      messagesError = _messageFrom(error);
      notifyListeners();
      return OlderMessagesLoadResult.none;
    }
  }

  Future<OlderMessagesLoadResult> _loadSparseCachedOlder({
    required ChatRepository repository,
    required ChatThread thread,
    required int selectionVersion,
    required int beforeMsgId,
    required int count,
    required bool quiet,
  }) async {
    final fallback = await repository.getAvailableCachedOlderMessages(
      thread.session,
      beforeMsgId: beforeMsgId,
      count: count,
    );
    if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
      return OlderMessagesLoadResult.none;
    }
    final changed = _mergeMessages(fallback.messages);
    if (fallback.messages.isNotEmpty) {
      _sparseCacheBeforeMsgId = _minimumMessageId(fallback.messages);
      await _resolveMissingSenderProfiles(fallback.messages);
    }
    if (!quiet) {
      messagesStatus = LoadStatus.idle;
      messagesError = null;
      notifyListeners();
    }
    return OlderMessagesLoadResult(
      changed: changed,
      reachedHistoryStart: fallback.reachedHistoryStart,
    );
  }

  @override
  Future<bool> sendImageMessage({
    required String fileName,
    required List<int> bytes,
    required int width,
    required int height,
  }) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null) return false;

    uploadStatus = LoadStatus.loading;
    uploadMessage = null;
    uploadProgress = const UploadProgress(
      sentBytes: 0,
      totalBytes: 1,
      label: '正在上传图片',
    );
    notifyListeners();

    try {
      final sent = await repository.sendImageMessage(
        thread.session,
        fileName: fileName,
        bytes: bytes,
        width: width,
        height: height,
        onUploadProgress: (progress) {
          if (_host.isCurrentSelection(thread.session, selectionVersion)) {
            _updateUploadProgress(progress);
          }
        },
      );
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      _mergeMessages([sent]);
      uploadStatus = LoadStatus.idle;
      uploadMessage = '图片发送完成';
      uploadProgress = null;
      notifyListeners();
      _scheduleSentMessageFollowUp(thread.session, [sent]);
      return true;
    } catch (error) {
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      uploadStatus = LoadStatus.failed;
      uploadMessage = _messageFrom(error);
      uploadProgress = null;
      notifyListeners();
      return false;
    }
  }

  @override
  Future<bool> sendVideoMessage({
    required String fileName,
    String? path,
    List<int>? bytes,
    required GeneratedVideoThumbnail thumbnail,
  }) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null) return false;

    uploadStatus = LoadStatus.loading;
    uploadMessage = null;
    uploadProgress = const UploadProgress(
      sentBytes: 0,
      totalBytes: 1,
      label: '正在准备视频',
    );
    notifyListeners();

    try {
      final sent = await repository.sendVideoMessage(
        thread.session,
        fileName: fileName,
        path: path,
        bytes: bytes,
        thumbnail: thumbnail,
        onUploadProgress: (progress) {
          if (_host.isCurrentSelection(thread.session, selectionVersion)) {
            _updateUploadProgress(progress);
          }
        },
      );
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      _mergeMessages([sent]);
      uploadStatus = LoadStatus.idle;
      uploadMessage = '视频发送完成';
      uploadProgress = null;
      notifyListeners();
      _scheduleSentMessageFollowUp(thread.session, [sent]);
      return true;
    } catch (error) {
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      uploadStatus = LoadStatus.failed;
      uploadMessage = _messageFrom(error);
      uploadProgress = null;
      notifyListeners();
      return false;
    }
  }

  @override
  Future<bool> sendNoteMessage({required NoteMessageDraft draft}) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || thread == null) return false;

    uploadStatus = LoadStatus.loading;
    uploadMessage = null;
    uploadProgress = const UploadProgress(
      sentBytes: 0,
      totalBytes: 1,
      label: '正在准备笔记',
    );
    notifyListeners();

    try {
      final sent = await repository.sendNoteMessage(
        thread.session,
        draft: draft,
        onUploadProgress: (progress) {
          if (_host.isCurrentSelection(thread.session, selectionVersion)) {
            _updateUploadProgress(progress);
          }
        },
      );
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      _mergeMessages([sent]);
      uploadStatus = LoadStatus.idle;
      uploadMessage = '笔记发送完成';
      uploadProgress = null;
      notifyListeners();
      _scheduleSentMessageFollowUp(thread.session, [sent]);
      return true;
    } catch (error) {
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      uploadStatus = LoadStatus.failed;
      uploadMessage = _messageFrom(error);
      uploadProgress = null;
      notifyListeners();
      return false;
    }
  }

  @override
  Future<NoteStrokeDocument?> resolveNoteStrokes(
    ChatMessagePayload payload, {
    SessionRef? session,
  }) {
    final repository = _host.repository;
    if (repository == null) return Future.value(null);
    return repository.resolveNoteStrokes(
      payload,
      session: session ?? _host.selectedThread?.session,
    );
  }

  void _updateUploadProgress(UploadProgress progress) {
    if (uploadStatus != LoadStatus.loading) return;
    final previous = uploadProgress;
    if (previous != null &&
        previous.label == progress.label &&
        previous.percent == progress.percent &&
        progress.percent < 100) {
      return;
    }
    uploadProgress = progress;
    notifyListeners();
  }

  @override
  Future<bool> sendTextMessage(String content, {String? quote}) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    final text = content.trim();
    if (repository == null || thread == null || text.isEmpty) return false;

    sendStatus = LoadStatus.loading;
    sendError = null;
    notifyListeners();

    try {
      final sent = await repository.sendTextMessage(
        thread.session,
        content: text,
        quote: quote,
      );
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      _mergeMessages([sent]);
      sendStatus = LoadStatus.idle;
      notifyListeners();
      _scheduleSentMessageFollowUp(thread.session, [sent]);
      return true;
    } catch (error) {
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      sendStatus = LoadStatus.failed;
      sendError = _messageFrom(error);
      notifyListeners();
      return false;
    }
  }

  @override
  Future<bool> forwardMessages(
    List<ChatMessage> sourceMessages,
    List<ChatThread> targetThreads,
  ) async {
    final repository = _host.repository;
    if (repository == null || sourceMessages.isEmpty || targetThreads.isEmpty) {
      return false;
    }

    sendStatus = LoadStatus.loading;
    sendError = null;
    notifyListeners();

    try {
      final forwarded = await repository.forwardMessages(
        sourceMessages,
        targetThreads,
      );
      if (_host.repository != repository) return false;
      _mergeForwardedMessages(forwarded);
      sendStatus = LoadStatus.idle;
      notifyListeners();
      for (final session
          in forwarded.map((message) => message.session).toSet()) {
        _scheduleSentMessageFollowUp(
          session,
          forwarded
              .where((message) => message.session == session)
              .toList(growable: false),
        );
      }
      return true;
    } catch (error) {
      if (_host.repository == repository) {
        sendStatus = LoadStatus.failed;
        sendError = _messageFrom(error);
        notifyListeners();
      }
      return false;
    }
  }

  @override
  Future<bool> revokeMessage(ChatMessage message) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null ||
        thread == null ||
        message.msgId <= 0 ||
        message.isRevoked ||
        !message.isMine(currentUserId)) {
      return false;
    }

    try {
      final updated = await repository.revokeMessage(thread.session, message);
      if (_host.repository != repository ||
          !_host.isCurrentSelection(thread.session, selectionVersion)) {
        return false;
      }
      _mergeMessages([updated]);
      _host.updateThread(
        thread.session,
        (item) =>
            _messageKey(item.latestMessage ?? message) == _messageKey(message)
            ? item.copyWith(latestMessage: updated)
            : item,
        resort: false,
      );
      messagesError = null;
      notifyListeners();
      return true;
    } catch (error) {
      if (_host.repository == repository &&
          _host.isCurrentSelection(thread.session, selectionVersion)) {
        messagesError = _messageFrom(error);
        notifyListeners();
      }
      return false;
    }
  }

  @override
  Future<bool> setSelectedThreadPinned(bool pinned) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    if (repository == null || thread == null || !_host.hasBootstrap) {
      return false;
    }
    if (thread.pinned == pinned) return true;

    final previousThreads = _host.threads.toList(growable: false);
    final previousSelected = thread;
    final optimisticSortTime = pinned
        ? DateTime.now().millisecondsSinceEpoch
        : thread.lastActivityTime;

    threadSettingsStatus = LoadStatus.loading;
    threadSettingsError = null;
    _host.updateThread(
      thread.session,
      (item) =>
          item.copyWith(pinned: pinned, lastActivityTime: optimisticSortTime),
      resort: true,
    );
    notifyListeners();

    try {
      final topSortTime = await repository.setThreadPinned(
        thread.session,
        pinned,
      );
      if (_host.repository != repository) return false;
      if (pinned && topSortTime > 0) {
        _host.updateThread(
          thread.session,
          (item) => item.copyWith(pinned: true, lastActivityTime: topSortTime),
          resort: true,
        );
      }
      threadSettingsStatus = LoadStatus.idle;
      notifyListeners();
      return true;
    } catch (error) {
      if (_host.repository == repository) {
        _host.restoreThreadState(previousThreads, previousSelected);
        threadSettingsStatus = LoadStatus.failed;
        threadSettingsError = _messageFrom(error);
        notifyListeners();
      }
      return false;
    }
  }

  @override
  Future<bool> setSelectedThreadMuted(bool muted) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    if (repository == null || thread == null || !_host.hasBootstrap) {
      return false;
    }
    if (thread.muted == muted) return true;

    final previousThreads = _host.threads.toList(growable: false);
    final previousSelected = thread;

    threadSettingsStatus = LoadStatus.loading;
    threadSettingsError = null;
    _host.updateThread(
      thread.session,
      (item) => item.copyWith(muted: muted),
      resort: false,
    );
    notifyListeners();

    try {
      await repository.setThreadMuted(thread.session, muted);
      if (_host.repository != repository) return false;
      threadSettingsStatus = LoadStatus.idle;
      notifyListeners();
      return true;
    } catch (error) {
      if (_host.repository == repository) {
        _host.restoreThreadState(previousThreads, previousSelected);
        threadSettingsStatus = LoadStatus.failed;
        threadSettingsError = _messageFrom(error);
        notifyListeners();
      }
      return false;
    }
  }

  // --- Read receipts ---

  Future<void> _refreshReadReceipts(SessionRef session) async {
    final repository = _host.repository;
    final selectionVersion = _host.selectionVersion;
    if (repository == null || !_readReceiptRequests.add(session.storageKey)) {
      return;
    }
    try {
      if (session.type == SessionType.single) {
        final status = await repository.checkMessageReadStatus(
          session,
          voiceMessages: _singleVoiceReadProbesFor(session),
        );
        if (_host.repository != repository ||
            !_host.isCurrentSelection(session, selectionVersion)) {
          return;
        }
        _messageReadStatusBySession[session.storageKey] = status;
      } else {
        final acks = await repository.getGroupMembersAcks(session);
        if (_host.repository != repository ||
            !_host.isCurrentSelection(session, selectionVersion)) {
          return;
        }
        _groupMemberMaxReadMsgIdsBySession[session.storageKey] = {
          for (final ack in acks.acks) ack.userId: ack.msgId,
        };
      }
      _readReceiptLoadedSessions.add(session.storageKey);
      if (_host.selectedThread?.session.storageKey == session.storageKey) {
        notifyListeners();
      }
    } catch (_) {
      // Read receipts are supplemental UI state. Keep messages usable when the
      // server-side receipt endpoint is unavailable.
    } finally {
      _readReceiptRequests.remove(session.storageKey);
    }
  }

  List<VoiceReadProbe> _singleVoiceReadProbesFor(SessionRef session) {
    if (session.type != SessionType.single) return const [];
    return messages
        .where(
          (message) =>
              message.sessionId == session.id &&
              message.sessionType == session.type &&
              message.kind == MessageKind.singleAudio &&
              !message.read &&
              message.msgId > 0,
        )
        .map(
          (message) => VoiceReadProbe(
            msgId: message.msgId,
            createdDate: message.createdTime,
          ),
        )
        .toList(growable: false);
  }

  Future<void> _confirmSelectedThreadRead(
    SessionRef session,
    List<ChatMessage> latest,
  ) async {
    final repository = _host.repository;
    if (repository == null) return;
    final maxMsgId = _maxReadableMsgIdFor(session, latest);
    if (maxMsgId <= 0) return;
    try {
      await repository.confirmReadMessages(session, maxMsgId: maxMsgId);
      _pendingReadAckSessions.remove(session.storageKey);
    } catch (_) {
      // Read acknowledgement is best-effort; keep the conversation usable.
    }
  }

  int _maxReadableMsgIdFor(SessionRef session, List<ChatMessage> latest) {
    var maxMsgId = 0;
    for (final source in [messages, latest]) {
      for (final message in source) {
        if (message.sessionId != session.id ||
            message.sessionType != session.type) {
          continue;
        }
        if (message.msgId > maxMsgId) maxMsgId = message.msgId;
      }
    }
    return maxMsgId;
  }

  void _markThreadReadLocally(SessionRef session) {
    _host.updateThread(
      session,
      (thread) => thread.copyWith(unreadCount: 0),
      resort: false,
    );
  }

  void _clearReadReceiptState() {
    _messageReadStatusBySession.clear();
    _groupMemberMaxReadMsgIdsBySession.clear();
    _readReceiptLoadedSessions.clear();
    _readReceiptRequests.clear();
  }

  // --- Sender profile resolution ---

  void _scheduleSentMessageFollowUp(
    SessionRef session,
    List<ChatMessage> sent,
  ) {
    unawaited(_runSentMessageFollowUp(session, sent));
  }

  Future<void> _runSentMessageFollowUp(
    SessionRef session,
    List<ChatMessage> sent,
  ) async {
    try {
      await _refreshReadReceipts(session);
      await _resolveMissingSenderProfiles(sent);
    } catch (error, stackTrace) {
      AppLogger.app(
        'Sent message follow-up failed session=${session.storageKey}',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _resolveMissingSenderProfiles(List<ChatMessage> incoming) async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    final selectionVersion = _host.selectionVersion;
    if (repository == null ||
        !_host.hasBootstrap ||
        thread == null ||
        !thread.isGroup ||
        incoming.isEmpty) {
      return;
    }

    final directory = _host.contactDirectory;
    final missingIds = incoming
        .map((message) => message.fromId)
        .where(
          (id) =>
              id > 0 &&
              id != currentUserId &&
              !directory.containsKey(id) &&
              !_contactProfileLookupFailures.contains(id),
        )
        .toSet();
    if (missingIds.isEmpty) return;

    try {
      final profiles = await repository.getContactProfiles(missingIds);
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) return;
      if (profiles.isEmpty) {
        _contactProfileLookupFailures.addAll(missingIds);
        return;
      }
      final resolvedIds = profiles.map((profile) => profile.userId).toSet();
      _contactProfileLookupFailures.addAll(missingIds.difference(resolvedIds));
      _host.mergeContactProfiles(profiles);
      notifyListeners();
    } catch (_) {
      if (!_host.isCurrentSelection(thread.session, selectionVersion)) return;
      _contactProfileLookupFailures.addAll(missingIds);
    }
  }

  // --- Message list bookkeeping ---

  bool _mergeMessages(List<ChatMessage> incoming) {
    if (incoming.isEmpty) return false;
    final selectedSession = _host.selectedThread?.session;
    if (selectedSession == null) return false;
    final scopedIncoming = incoming
        .where((message) => message.session == selectedSession)
        .toList(growable: false);
    if (scopedIncoming.isEmpty) return false;

    final additionsByKey = <String, ChatMessage>{};
    final replacementsByKey = <String, ChatMessage>{};
    for (final message in scopedIncoming) {
      final key = _messageKey(message);
      if (_messageKeys.contains(key)) {
        replacementsByKey[key] = message;
      } else {
        additionsByKey[key] = message;
      }
    }

    var changed = false;
    if (replacementsByKey.isNotEmpty) {
      for (var index = 0; index < messages.length; index += 1) {
        final replacement = replacementsByKey[_messageKey(messages[index])];
        if (replacement == null) continue;
        messages[index] = replacement;
        changed = true;
      }
    }

    if (additionsByKey.isNotEmpty) {
      final additions = additionsByKey.values.toList(growable: false)
        ..sort(_compareMessages);
      _messageKeys.addAll(additionsByKey.keys);
      if (messages.isEmpty) {
        messages.addAll(additions);
      } else if (_compareMessages(additions.last, messages.first) <= 0) {
        messages.insertAll(0, additions);
      } else if (_compareMessages(messages.last, additions.first) <= 0) {
        messages.addAll(additions);
      } else {
        messages
          ..addAll(additions)
          ..sort(_compareMessages);
      }
      changed = true;
    }

    if (changed) _messagesVersion += 1;
    return changed;
  }

  void _mergeForwardedMessages(List<ChatMessage> forwarded) {
    if (forwarded.isEmpty) return;

    final selected = _host.selectedThread;
    if (selected != null) {
      final selectedMessages = forwarded
          .where((message) => message.session == selected.session)
          .toList(growable: false);
      _mergeMessages(selectedMessages);
    }

    final latestBySession = <SessionRef, ChatMessage>{};
    for (final message in forwarded) {
      final previous = latestBySession[message.session];
      if (previous == null || _compareMessages(previous, message) <= 0) {
        latestBySession[message.session] = message;
      }
    }
    for (final entry in latestBySession.entries) {
      _host.updateThread(
        entry.key,
        (thread) => thread.copyWith(
          latestMessage: entry.value,
          lastActivityTime: entry.value.createdTime,
        ),
        resort: true,
      );
    }
  }

  void _clearMessages() {
    _oldestContiguousHistoryMsgId = 0;
    _sparseCacheBeforeMsgId = 0;
    _usingSparseCacheFallback = false;
    if (messages.isEmpty && _messageKeys.isEmpty) return;
    messages.clear();
    _messageKeys.clear();
    _messagesVersion += 1;
  }

  int _minimumMessageId(Iterable<ChatMessage> source) {
    var minimum = 0;
    for (final message in source) {
      final msgId = message.msgId;
      if (msgId <= 0) continue;
      if (minimum == 0 || msgId < minimum) minimum = msgId;
    }
    return minimum;
  }

  int get _historyBeforeMsgId {
    if (_oldestContiguousHistoryMsgId > 0) return _oldestContiguousHistoryMsgId;
    for (final message in messages) {
      if (message.msgId > 0) return message.msgId;
    }
    return 0;
  }

  void _recordHistoryPage(List<ChatMessage> page) {
    final validMsgIds = page
        .map((message) => message.msgId)
        .where((msgId) => msgId > 0)
        .toList(growable: false);
    if (validMsgIds.isEmpty) return;
    validMsgIds.sort();
    final oldest = validMsgIds.first;
    if (_oldestContiguousHistoryMsgId <= 0 ||
        oldest < _oldestContiguousHistoryMsgId) {
      _oldestContiguousHistoryMsgId = oldest;
    }
  }

  int _compareMessages(ChatMessage a, ChatMessage b) {
    final timeCompare = a.createdTime.compareTo(b.createdTime);
    if (timeCompare != 0) return timeCompare;
    return a.msgId.compareTo(b.msgId);
  }

  String _messageKey(ChatMessage message) {
    if (message.msgId > 0) return 'msg:${message.msgId}';
    if (message.token.isNotEmpty) return 'token:${message.token}';
    return 'local:${message.sessionId}:${message.createdTime}:${message.fromId}';
  }

  String _messageFrom(Object error) {
    if (error is UserTokenException) return error.message;
    if (error is XYApiException) return error.toString();
    return error.toString();
  }
}
