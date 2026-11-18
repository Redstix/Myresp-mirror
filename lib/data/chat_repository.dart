import 'package:uuid/uuid.dart';

import '../core/auth_session.dart';
import 'bootstrap_data.dart';
import 'bootstrap_repository.dart';
import 'chat_history_page.dart';
import 'contact_repository.dart';
import 'contact_tools_models.dart';
import 'full_message_cache.dart';
import 'local/home_cache_store.dart';
import 'local/message_cache_store.dart';
import 'message_repository.dart';
import 'models.dart';
import 'note_message.dart';
import 'note_strokes.dart';
import 'note_strokes_repository.dart';
import 'read_receipts.dart';
import 'upload_file_source.dart';
import 'video_thumbnail_generator.dart';
import 'xy_api_client.dart';

/// 组合门面：持有四个聚焦仓库并委派，对外保持原有 API 不变。
///
/// 聚焦仓库各司其职——[MessageRepository]（消息）、[BootstrapRepository]（首页
/// 启动数据）、[ContactRepository]（联系人/会话设置）、[NoteStrokesRepository]
/// （笔记笔迹）。跨缓存的统计/清理与生命周期由本门面直接协调。
class ChatRepository {
  ChatRepository(
    XYApiClient api, {
    MessageCacheStore? messageCache,
    HomeCacheStore? homeCache,
    Uuid? uuid,
    DateTime Function()? now,
  }) : _api = api,
       _messageCache = messageCache,
       _homeCache = homeCache,
       _message = MessageRepository(
         api,
         messageCache: messageCache,
         uuid: uuid,
         now: now,
       ),
       _bootstrap = BootstrapRepository(api, homeCache: homeCache),
       _contact = ContactRepository(api),
       _noteStrokes = NoteStrokesRepository(api);

  final XYApiClient _api;
  final MessageCacheStore? _messageCache;
  final HomeCacheStore? _homeCache;
  final MessageRepository _message;
  final BootstrapRepository _bootstrap;
  final ContactRepository _contact;
  final NoteStrokesRepository _noteStrokes;

  AuthSession get session => _api.session;

  // --- Bootstrap ---

  Future<BootstrapData> bootstrap({bool preferCache = false}) =>
      _bootstrap.bootstrap(preferCache: preferCache);

  Future<BootstrapData?> getCachedBootstrap() =>
      _bootstrap.getCachedBootstrap();

  // --- Messages ---

  Future<List<ChatMessage>> getLatestMessages(
    SessionRef session, {
    int count = 50,
  }) => _message.getLatestMessages(session, count: count);

  Future<List<ChatMessage>> getCachedRecentMessages(
    SessionRef session, {
    int count = 80,
  }) => _message.getCachedRecentMessages(session, count: count);

  Future<ChatHistoryPage> getOlderMessages(
    SessionRef session, {
    required int beforeMsgId,
    int count = 50,
  }) => _message.getOlderMessages(
    session,
    beforeMsgId: beforeMsgId,
    count: count,
  );

  Future<ChatHistoryPage> getCachedOlderMessages(
    SessionRef session, {
    required int beforeMsgId,
    int count = 50,
  }) => _message.getCachedOlderMessages(
    session,
    beforeMsgId: beforeMsgId,
    count: count,
  );

  Future<ChatHistoryPage> getAvailableCachedOlderMessages(
    SessionRef session, {
    required int beforeMsgId,
    int count = 50,
  }) => _message.getAvailableCachedOlderMessages(
    session,
    beforeMsgId: beforeMsgId,
    count: count,
  );

  Future<ChatMessage?> findCachedMessageOnDate(
    SessionRef session, {
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) => _message.findCachedMessageOnDate(
    session,
    date: date,
    payloadTypes: payloadTypes,
  );

  Future<ChatMessage?> findNearestCachedMessageToDate(
    SessionRef session, {
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) => _message.findNearestCachedMessageToDate(
    session,
    date: date,
    payloadTypes: payloadTypes,
  );

  Future<List<ChatMessage>> searchCachedMessages(
    SessionRef session, {
    required String query,
    Set<ChatMessagePayloadType>? payloadTypes,
    int limit = 200,
  }) => _message.searchCachedMessages(
    session,
    query: query,
    payloadTypes: payloadTypes,
    limit: limit,
  );

  Future<ChatMessage> sendTextMessage(
    SessionRef session, {
    required String content,
    String? quote,
  }) => _message.sendTextMessage(session, content: content, quote: quote);

  Future<ChatMessage> sendImageMessage(
    SessionRef session, {
    required String fileName,
    required List<int> bytes,
    required int width,
    required int height,
    UploadProgressCallback? onUploadProgress,
  }) => _message.sendImageMessage(
    session,
    fileName: fileName,
    bytes: bytes,
    width: width,
    height: height,
    onUploadProgress: onUploadProgress,
  );

  Future<ChatMessage> sendVideoMessage(
    SessionRef session, {
    required String fileName,
    String? path,
    List<int>? bytes,
    required GeneratedVideoThumbnail thumbnail,
    UploadProgressCallback? onUploadProgress,
  }) => _message.sendVideoMessage(
    session,
    fileName: fileName,
    path: path,
    bytes: bytes,
    thumbnail: thumbnail,
    onUploadProgress: onUploadProgress,
  );

  Future<ChatMessage> sendNoteMessage(
    SessionRef session, {
    required NoteMessageDraft draft,
    UploadProgressCallback? onUploadProgress,
  }) => _message.sendNoteMessage(
    session,
    draft: draft,
    onUploadProgress: onUploadProgress,
  );

  Future<List<ChatMessage>> forwardMessages(
    List<ChatMessage> sourceMessages,
    List<ChatThread> targetThreads,
  ) => _message.forwardMessages(sourceMessages, targetThreads);

  Future<ChatMessage> revokeMessage(SessionRef session, ChatMessage message) =>
      _message.revokeMessage(session, message);

  Future<MessageReadStatus> checkMessageReadStatus(
    SessionRef session, {
    Iterable<VoiceReadProbe> voiceMessages = const [],
  }) => _message.checkMessageReadStatus(session, voiceMessages: voiceMessages);

  Future<GroupMembersAcks> getGroupMembersAcks(SessionRef session) =>
      _message.getGroupMembersAcks(session);

  Future<void> confirmReadMessages(
    SessionRef session, {
    required int maxMsgId,
  }) => _message.confirmReadMessages(session, maxMsgId: maxMsgId);

  Future<FullMessageCacheResult> cacheAllMessageMetadata({
    required Iterable<ChatThread> threads,
    FullMessageCacheOptions options = const FullMessageCacheOptions(),
    FullMessageCacheCancelToken? cancelToken,
    FullMessageCacheProgressCallback? onProgress,
  }) => _message.cacheAllMessageMetadata(
    threads: threads,
    options: options,
    cancelToken: cancelToken,
    onProgress: onProgress,
  );

  // --- Note strokes ---

  Future<NoteStrokeDocument?> resolveNoteStrokes(
    ChatMessagePayload payload, {
    SessionRef? session,
  }) => _noteStrokes.resolveNoteStrokes(payload, session: session);

  // --- Contacts / thread settings ---

  Future<int> setThreadPinned(SessionRef session, bool pinned) =>
      _contact.setThreadPinned(session, pinned);

  Future<void> setThreadMuted(SessionRef session, bool muted) =>
      _contact.setThreadMuted(session, muted);

  Future<List<ContactProfile>> getContactProfiles(Iterable<int> userIds) =>
      _contact.getContactProfiles(userIds);

  Future<ContactSearchResponse> searchContacts(
    String keywords, {
    int page = 0,
    int size = 10,
  }) => _contact.searchContacts(keywords, page: page, size: size);

  Future<List<FriendRequestEntry>> sendFriendRequest(int friendId) =>
      _contact.sendFriendRequest(friendId);

  Future<FriendRequestListResponse> getFriendRequests({
    int lastTime = -1,
    bool isAll = true,
  }) => _contact.getFriendRequests(lastTime: lastTime, isAll: isAll);

  Future<FriendRequestEntry> agreeFriendRequest(String requestId) =>
      _contact.agreeFriendRequest(requestId);

  Future<CreateGroupResult> createChatGroup({
    required String name,
    required Iterable<int> memberIds,
    String type = chatGroupMenuType,
    int groupType = defaultCreateGroupType,
  }) => _contact.createChatGroup(
    name: name,
    memberIds: memberIds,
    type: type,
    groupType: groupType,
  );

  Future<void> updateChatGroup({
    required int groupId,
    required String name,
    Iterable<int> joinedMemberIds = const [],
    Iterable<int> removedMemberIds = const [],
  }) => _contact.updateChatGroup(
    groupId: groupId,
    name: name,
    joinedMemberIds: joinedMemberIds,
    removedMemberIds: removedMemberIds,
  );

  Future<void> deleteChatGroup(int groupId, {required bool sync}) =>
      _contact.deleteChatGroup(groupId, sync: sync);

  Future<void> quitChatGroup(int groupId) => _contact.quitChatGroup(groupId);

  // --- Cross-cutting cache management + lifecycle ---

  Future<MessageCacheStats> getMessageCacheStats({
    SessionRef? currentSession,
  }) async {
    final hasHomeSnapshot =
        await _homeCache?.hasBootstrap(accountUserId: session.userId) ?? false;
    final cache = _messageCache;
    if (cache == null) {
      return MessageCacheStats(
        totalMessages: 0,
        currentSessionMessages: 0,
        cachedSessions: 0,
        hasHomeSnapshot: hasHomeSnapshot,
      );
    }
    final stats = await cache.statsForAccount(
      accountUserId: session.userId,
      currentSession: currentSession,
    );
    return MessageCacheStats(
      totalMessages: stats.totalMessages,
      currentSessionMessages: stats.currentSessionMessages,
      cachedSessions: stats.cachedSessions,
      hasHomeSnapshot: hasHomeSnapshot,
      fullyCachedSessions: stats.fullyCachedSessions,
      currentSessionFullyCached: stats.currentSessionFullyCached,
    );
  }

  Future<void> clearMessageCache() async {
    await _messageCache?.deleteAccount(session.userId);
  }

  Future<void> clearAccountCache() async {
    await _messageCache?.deleteAccount(session.userId);
    await _homeCache?.deleteAccount(session.userId);
  }

  Future<void> clearSessionMessageCache(SessionRef session) async {
    await _messageCache?.deleteSession(
      accountUserId: this.session.userId,
      session: session,
    );
  }

  void close() {
    _api.close();
  }
}
