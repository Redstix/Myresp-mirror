import 'dart:async';

import '../core/auth_session.dart';
import '../core/app_logger.dart';
import '../data/chat_repository.dart';
import '../data/contact_tools_models.dart';
import '../data/local/app_database.dart';
import '../data/local/home_cache_store.dart';
import '../data/local/message_cache_store.dart';
import '../data/models.dart';
import '../data/note_message.dart';
import '../data/note_strokes.dart';
import '../data/read_receipts.dart';
import '../data/realtime/realtime_connection_factory.dart';
import '../data/session_store.dart';
import '../data/user_token_client.dart';
import '../data/video_thumbnail_generator.dart';
import '../data/xy_api_client.dart';
import 'cache_controller.dart';
import 'bootstrap_controller.dart';
import 'chat_session_scope.dart';
import 'contact_tools_controller.dart';
import 'conversation_controller.dart';
import 'conversation_controller_impl.dart';
import 'conversation_host.dart';
import 'group_management_controller.dart';
import 'auth_controller.dart';
import 'realtime_coordinator.dart';
import 'package:flutter/foundation.dart';

export 'conversation_controller.dart'
    show
        ConversationController,
        ConversationUiStatus,
        LoadStatus,
        OlderMessagesLoadResult;
export 'auth_controller.dart' show AuthStatus, AuthController;

typedef ChatRepositoryFactory = ChatRepository Function(AuthSession session);

/// 瘦协调器：持有各聚焦子控制器 + [ChatSessionScope] + [RealtimeCoordinator]，
/// 只负责生命周期与跨控制器接线（账号会话原语、仓库替换、线程选择 + 轮询、实时
/// 事件路由），并实现各子控制器所需的宿主接口。领域状态/操作一律经子控制器
/// （`auth`/`bootstrap`/`cache`/`contactTools`/`conversation`）访问——本类不再
/// 重复暴露它们的 API。仍 `implements ConversationController` 作为会话选择编排
/// 面与测试注入缝（`conversationControllerProvider` 返回 [conversation] 真实例）。
class AppController extends ChangeNotifier
    implements
        ConversationController,
        ConversationHost,
        CacheHost,
        ContactToolsHost,
        GroupManagementHost,
        BootstrapHost,
        AuthHost {
  AppController({
    SessionStore? sessionStore,
    AppDatabase? database,
    UserTokenClient? userTokenClient,
    RealtimeConnectionFactory? realtimeFactory,
    ChatRepositoryFactory? repositoryFactory,
  }) : _sessionStore = sessionStore ?? SessionStore(),
       _database = database,
       _ownsDatabase = database == null && repositoryFactory == null,
       _realtimeFactory = realtimeFactory ?? createDefaultRealtimeConnection,
       _providedRepositoryFactory = repositoryFactory {
    _auth = AuthController(
      sessionStore: _sessionStore,
      userTokenClient: userTokenClient ?? UserTokenClient(),
      ownsUserTokenClient: userTokenClient == null,
      host: this,
    );
    _auth.addListener(notifyListeners);
    _conversation = ConversationControllerImpl(host: this);
    _conversation.addListener(notifyListeners);
    _bootstrap = BootstrapController(scope: _scope, host: this);
    _bootstrap.addListener(notifyListeners);
    _cache = CacheController(host: this);
    _cache.addListener(notifyListeners);
    _contactTools = ContactToolsController(host: this);
    _contactTools.addListener(notifyListeners);
    _groupManagement = GroupManagementController(host: this);
    _groupManagement.addListener(notifyListeners);
    _realtimeCoordinator = RealtimeCoordinator(
      factory: _realtimeFactory,
      selectedThread: () => selectedThread,
      onRefreshBootstrap: () => refreshBootstrapQuietly(),
      onRefreshSelectedMessages: () => loadLatestMessages(quiet: true),
      onRefreshReadReceipts: (session) =>
          _conversation.refreshReadReceipts(session),
    );
  }

  late final AuthController _auth;
  late final ConversationControllerImpl _conversation;
  late final BootstrapController _bootstrap;
  late final CacheController _cache;
  late final ContactToolsController _contactTools;
  late final GroupManagementController _groupManagement;
  late final RealtimeCoordinator _realtimeCoordinator;

  /// 真实的会话控制器实例，供 conversationControllerProvider 暴露给聊天 UI。
  ConversationController get conversation => _conversation;

  /// 各聚焦子控制器实例，经对应 provider 暴露给 UI；这是各领域状态/操作的
  /// 唯一访问点（协调器不再提供同名透传）。
  AuthController get auth => _auth;
  BootstrapController get bootstrap => _bootstrap;
  CacheController get cache => _cache;
  ContactToolsController get contactTools => _contactTools;
  GroupManagementController get groupManagement => _groupManagement;

  final SessionStore _sessionStore;
  AppDatabase? _database;
  final bool _ownsDatabase;
  final RealtimeConnectionFactory _realtimeFactory;
  final ChatRepositoryFactory? _providedRepositoryFactory;

  final ChatSessionScope _scope = ChatSessionScope();
  Timer? _pollingTimer;
  bool _pollingBusy = false;

  // 选中会话的变化信号：选中线程归 [ChatSessionScope]（非 Listenable），而
  // UI（如 home_screen）需在选中变化时重建侧栏高亮，又不希望被会话消息流的
  // 高频通知波及。故此处单独暴露一个仅在选中变化时触发的轻量 Listenable。
  final ValueNotifier<int> _selectionRevision = ValueNotifier<int>(0);

  /// 仅在选中会话变化时触发的信号源；供 home_screen 与协调器的 bootstrap
  /// 通知合并监听，从而避免被会话消息/上传进度等高频通知引起的重建。
  Listenable get selectionListenable => _selectionRevision;

  @override
  int get currentUserId => _scope.currentUserId;

  @override
  ChatRepository? get repository => _scope.repository;

  @override
  ChatThread? get selectedThread => _scope.selectedThread;
  set selectedThread(ChatThread? thread) => _scope.selectedThread = thread;

  @override
  int get selectionVersion => _scope.selectionVersion;

  @override
  bool get hasBootstrap => _bootstrap.hasBootstrap;

  @override
  List<ChatMessage> get messages => _conversation.messages;

  @override
  List<ChatThread> get threads => _bootstrap.threads;

  @override
  Map<int, ContactProfile> get contactDirectory => _bootstrap.contactDirectory;

  @override
  GroupInfo? groupFor(SessionRef session) => _bootstrap.groupFor(session);

  @override
  int get messagesVersion => _conversation.messagesVersion;

  @override
  ConversationUiStatus get conversationStatus =>
      _conversation.conversationStatus;

  @override
  int openedUnreadCountFor(SessionRef session) =>
      _conversation.openedUnreadCountFor(session);

  @override
  MessageReadReceipt? readReceiptFor(ChatMessage message) =>
      _conversation.readReceiptFor(message);

  @override
  Future<void> loadBootstrap({bool cacheFirst = true}) =>
      _bootstrap.loadBootstrap(cacheFirst: cacheFirst);

  @override
  Future<void> refreshBootstrapQuietly() =>
      _bootstrap.refreshBootstrapQuietly();

  @override
  Future<void> selectThread(ChatThread thread) async {
    final selectionVersion = _scope.beginSelection(thread);
    _selectionRevision.value += 1;
    _conversation.onThreadSelected(thread);
    _stopPolling();
    await _sessionStore.saveSelectedSessionKey(thread.session.storageKey);
    if (!isCurrentSelection(thread.session, selectionVersion)) return;
    notifyListeners();
    await _conversation.loadCachedMessages();
    if (!isCurrentSelection(thread.session, selectionVersion)) return;
    await _conversation.loadLatestMessages();
    if (!isCurrentSelection(thread.session, selectionVersion)) return;
    _startPolling();
  }

  @override
  Future<ChatMessage?> findCachedMessageOnDate({
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) => _conversation.findCachedMessageOnDate(
    date: date,
    payloadTypes: payloadTypes,
  );

  @override
  Future<ChatMessage?> findNearestCachedMessageToDate({
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) => _conversation.findNearestCachedMessageToDate(
    date: date,
    payloadTypes: payloadTypes,
  );

  @override
  Future<List<ChatMessage>> searchCachedMessages({
    required String query,
    Set<ChatMessagePayloadType>? payloadTypes,
    int limit = 200,
  }) => _conversation.searchCachedMessages(
    query: query,
    payloadTypes: payloadTypes,
    limit: limit,
  );

  @override
  Future<void> loadLatestMessages({bool quiet = false}) =>
      _conversation.loadLatestMessages(quiet: quiet);

  @override
  Future<OlderMessagesLoadResult> loadOlderMessages({
    bool quiet = false,
    int count = 50,
  }) => _conversation.loadOlderMessages(quiet: quiet, count: count);

  @override
  Future<bool> sendImageMessage({
    required String fileName,
    required List<int> bytes,
    required int width,
    required int height,
  }) => _conversation.sendImageMessage(
    fileName: fileName,
    bytes: bytes,
    width: width,
    height: height,
  );

  @override
  Future<bool> sendVideoMessage({
    required String fileName,
    String? path,
    List<int>? bytes,
    required GeneratedVideoThumbnail thumbnail,
  }) => _conversation.sendVideoMessage(
    fileName: fileName,
    path: path,
    bytes: bytes,
    thumbnail: thumbnail,
  );

  @override
  Future<bool> sendNoteMessage({required NoteMessageDraft draft}) =>
      _conversation.sendNoteMessage(draft: draft);

  @override
  Future<NoteStrokeDocument?> resolveNoteStrokes(
    ChatMessagePayload payload, {
    SessionRef? session,
  }) => _conversation.resolveNoteStrokes(payload, session: session);

  @override
  Future<bool> sendTextMessage(String content, {String? quote}) =>
      _conversation.sendTextMessage(content, quote: quote);

  @override
  Future<bool> forwardMessages(
    List<ChatMessage> sourceMessages,
    List<ChatThread> targetThreads,
  ) => _conversation.forwardMessages(sourceMessages, targetThreads);

  @override
  Future<bool> revokeMessage(ChatMessage message) =>
      _conversation.revokeMessage(message);

  @override
  Future<bool> setSelectedThreadPinned(bool pinned) =>
      _conversation.setSelectedThreadPinned(pinned);

  @override
  Future<bool> setSelectedThreadMuted(bool muted) =>
      _conversation.setSelectedThreadMuted(muted);

  @override
  ChatThread mergeCreatedGroup(
    CreateGroupResult result,
    Iterable<int> memberIds,
  ) => _bootstrap.mergeCreatedGroup(result, memberIds);

  @override
  bool isCurrentSelection(SessionRef session, int selectionVersion) {
    return _scope.isCurrentSelection(session, selectionVersion);
  }

  @override
  void updateThread(
    SessionRef session,
    ChatThread Function(ChatThread thread) update, {
    required bool resort,
  }) => _bootstrap.updateThread(session, update, resort: resort);

  @override
  void restoreThreadState(List<ChatThread> threads, ChatThread? selected) =>
      _bootstrap.restoreThreadState(threads, selected);

  @override
  void mergeContactProfiles(List<ContactProfile> profiles) =>
      _bootstrap.mergeContactProfiles(profiles);

  @override
  void applyGroupUpdate(
    SessionRef session, {
    required String name,
    Iterable<int> joinedMemberIds = const [],
    Iterable<int> removedMemberIds = const [],
  }) => _bootstrap.applyGroupUpdate(
    session,
    name: name,
    joinedMemberIds: joinedMemberIds,
    removedMemberIds: removedMemberIds,
  );

  @override
  Future<void> removeGroupSession(SessionRef session) async {
    final repository = this.repository;
    _stopPolling();
    if (repository != null) {
      try {
        await repository.clearSessionMessageCache(session);
      } catch (error, stackTrace) {
        AppLogger.app(
          'Failed to clear removed group cache session=${session.storageKey}',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
    _bootstrap.removeGroup(session);
    _conversation.reset();
    _selectionRevision.value += 1;
    if (threads.isNotEmpty) {
      await selectThread(threads.first);
    } else {
      notifyListeners();
    }
  }

  @override
  Future<void> onBootstrapApplied(UserInfo? currentUser) =>
      _auth.updateCurrentAccountProfile(currentUser);

  @override
  void clearSenderProfileLookupFailures() =>
      _conversation.clearSenderProfileLookupFailures();

  @override
  Future<void> restoreSelectedThread() async {
    if (threads.isEmpty) return;
    final key = await _sessionStore.loadSelectedSessionKey();
    final restored = key == null
        ? null
        : threads.where((item) => item.session.storageKey == key).firstOrNull;
    await selectThread(restored ?? threads.first);
  }

  void _startPolling() {
    _pollingTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      if (_pollingBusy || selectedThread == null) return;
      _pollingBusy = true;
      try {
        await loadLatestMessages(quiet: true);
      } finally {
        _pollingBusy = false;
      }
    });
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _pollingBusy = false;
  }

  @visibleForTesting
  void startRealtimeForTesting(AuthSession session) {
    _realtimeCoordinator.start(session);
  }

  void _replaceRepository(ChatRepository? repository) {
    _cache.reset();
    _realtimeCoordinator.stop();
    _scope.bindRepository(repository);
  }

  @override
  void clearConversationMessages() => _conversation.clearMessages();

  // --- AuthHost：会话生命周期原语（保持与原 _openJwtSession / signOut 同序） ---

  @override
  void prepareNewSession(AuthSession session) {
    _stopPolling();
    _bootstrap.bootstrapData = null;
    _scope.clearSelection();
    _conversation.reset();
    _contactTools.reset();
    _groupManagement.reset();
    _bootstrap.bootstrapStatus = LoadStatus.idle;
    _bootstrap.bootstrapError = null;
    _replaceRepository(
      (_providedRepositoryFactory ?? _createDefaultRepository)(session),
    );
  }

  @override
  void startRealtime(AuthSession session) =>
      _realtimeCoordinator.start(session);

  @override
  void unbindRepository() => _replaceRepository(null);

  @override
  void tearDownSession() {
    _stopPolling();
    _replaceRepository(null);
    _bootstrap.bootstrapData = null;
    _scope.clearSelection();
    _conversation.reset();
    _contactTools.reset();
    _groupManagement.reset();
  }

  @override
  void dispose() {
    _stopPolling();
    _realtimeCoordinator.stop();
    _replaceRepository(null);
    _conversation.removeListener(notifyListeners);
    _conversation.dispose();
    _bootstrap.removeListener(notifyListeners);
    _bootstrap.dispose();
    _cache.removeListener(notifyListeners);
    _cache.dispose();
    _contactTools.removeListener(notifyListeners);
    _contactTools.dispose();
    _groupManagement.removeListener(notifyListeners);
    _groupManagement.dispose();
    _auth.removeListener(notifyListeners);
    _auth.dispose();
    _selectionRevision.dispose();
    if (_ownsDatabase && _database != null) unawaited(_database!.close());
    super.dispose();
  }

  ChatRepository _createDefaultRepository(AuthSession session) {
    final database = _database ??= AppDatabase();
    return ChatRepository(
      XYApiClient(session: session),
      messageCache: MessageCacheStore(database),
      homeCache: HomeCacheStore(database),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    if (!iterator.moveNext()) return null;
    return iterator.current;
  }
}
