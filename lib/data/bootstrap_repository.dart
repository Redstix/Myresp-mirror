import '../core/app_logger.dart';
import '../core/auth_session.dart';
import 'bootstrap_data.dart';
import 'local/home_cache_store.dart';
import 'models.dart';
import 'xy_api_client.dart';

/// 负责首页 bootstrap 数据的组装（联系人 + 群组 + 最近会话 + 未读）与本地快照缓存。
class BootstrapRepository {
  BootstrapRepository(this._api, {HomeCacheStore? homeCache})
    : _homeCache = homeCache;

  final XYApiClient _api;
  final HomeCacheStore? _homeCache;

  AuthSession get session => _api.session;

  Future<BootstrapData> bootstrap({bool preferCache = false}) async {
    if (preferCache) {
      final cached = await getCachedBootstrap();
      if (cached != null) return cached;
    }
    // 最近会话/未读数属补充信息，失败不应阻断启动；与联系人/群组并行拉取。
    final recentFuture = _tryFetchOptional(
      () => _api.getRecentSessions(),
      'recent sessions',
    );
    final unreadFuture = _tryFetchOptional(
      () => _api.getUnreadMessages(),
      'unread messages',
    );
    try {
      final contacts = await _api.getContacts();
      final groups = await _api.getGroups();
      final groupContacts = await _getMissingGroupContacts(contacts, groups);
      final recent = await recentFuture;
      final unread = await unreadFuture;
      final data = BootstrapData(
        currentUser: contacts.self,
        contacts: contacts,
        groups: groups,
        contactDirectory: _buildContactDirectory(
          contacts,
          extraProfiles: groupContacts,
        ),
        threads: _buildThreads(contacts, groups, recent, unread),
      );
      await _cacheBootstrap(data);
      return data;
    } catch (_) {
      final cached = await getCachedBootstrap();
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<BootstrapData?> getCachedBootstrap() {
    final cache = _homeCache;
    if (cache == null) return Future.value(null);
    return cache.getBootstrap(accountUserId: session.userId);
  }

  /// 拉取可选的补充数据：失败时记录日志并返回 null，而不是中断流程。
  Future<T?> _tryFetchOptional<T>(
    Future<T> Function() fetch,
    String label,
  ) async {
    try {
      return await fetch();
    } catch (error, stackTrace) {
      AppLogger.app(
        'Bootstrap optional fetch failed: $label',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  Future<void> _cacheBootstrap(BootstrapData data) async {
    final cache = _homeCache;
    if (cache == null) return;
    try {
      await cache.putBootstrap(accountUserId: session.userId, data: data);
    } catch (error, stackTrace) {
      AppLogger.app(
        'Failed to write home bootstrap cache',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<ContactProfile>> _getMissingGroupContacts(
    ContactsResponse contacts,
    GroupsResponse groups,
  ) async {
    final knownIds = <int>{
      for (final user in contacts.selfUsers) user.userId,
      for (final user in contacts.users) user.userId,
    };
    final missingIds = groups.groups
        .expand((group) => group.members)
        .map((member) => member.userId)
        .where((id) => id > 0 && !knownIds.contains(id))
        .toSet();
    if (missingIds.isEmpty) return const [];

    try {
      return await _api.getSpecificContacts(missingIds);
    } catch (_) {
      return const [];
    }
  }

  Map<int, ContactProfile> _buildContactDirectory(
    ContactsResponse contacts, {
    Iterable<ContactProfile> extraProfiles = const [],
  }) {
    final directory = <int, ContactProfile>{};
    for (final user in contacts.selfUsers) {
      directory[user.userId] = ContactProfile.fromUser(user);
    }
    for (final user in contacts.users) {
      directory[user.userId] = ContactProfile.fromUser(user);
    }
    for (final profile in extraProfiles) {
      final existing = directory[profile.userId];
      directory[profile.userId] = existing == null
          ? profile
          : profile.merge(existing);
    }
    return Map.unmodifiable(directory);
  }

  List<ChatThread> _buildThreads(
    ContactsResponse contacts,
    GroupsResponse groups,
    RecentSessionsResponse? recent,
    UnreadMessagesResponse? unread,
  ) {
    final selfId = session.userId;
    final relationshipUserIds = contacts.relationships
        .where((item) => item.userId != selfId && !item.departed)
        .map((item) => item.userId)
        .toSet();

    final usersById = {
      for (final user in contacts.users) user.userId: user,
      for (final user in contacts.selfUsers) user.userId: user,
    };

    final directThreads = relationshipUserIds
        .map((id) => usersById[id])
        .whereType<UserInfo>()
        .map(
          (user) => ChatThread(
            session: SessionRef(id: user.userId, type: SessionType.single),
            title: user.displayName,
            subtitle: user.schoolName,
            avatarUrl: user.avatar,
            membersCount: 1,
          ),
        );

    final groupThreads = groups.groups.map(
      (group) => ChatThread(
        session: group.session,
        title: group.name.isEmpty ? '群聊 ${group.id}' : group.name,
        subtitle: group.type,
        avatarUrl: '',
        membersCount: group.activeMembers.length,
      ),
    );

    final recentByKey = {
      for (final item in recent?.sessions ?? const <RecentSessionInfo>[])
        item.session.storageKey: item,
    };
    final unreadByKey = {
      for (final item in unread?.sessions ?? const <UnreadSessionInfo>[])
        item.session.storageKey: item,
    };

    final threads = [...groupThreads, ...directThreads]
        .map((thread) {
          final recentInfo = recentByKey[thread.session.storageKey];
          final unreadInfo = unreadByKey[thread.session.storageKey];
          final latestMessage = _newerMessage(
            unreadInfo?.latestMessage,
            recentInfo?.latestMessage,
          );
          final lastActivityTime = _latestActivityTime(
            recentInfo?.sortTime ?? 0,
            unreadInfo?.latestMessage?.createdTime ?? 0,
          );
          return thread.copyWith(
            latestMessage: latestMessage,
            lastActivityTime: lastActivityTime,
            pinned: recentInfo?.pinned,
            muted: recentInfo?.muted,
            unreadCount: unreadInfo?.unreadCount,
          );
        })
        .toList(growable: false);

    threads.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final activityCompare = b.lastActivityTime.compareTo(a.lastActivityTime);
      if (activityCompare != 0) return activityCompare;
      if (a.isGroup != b.isGroup) return a.isGroup ? -1 : 1;
      return a.title.compareTo(b.title);
    });
    return threads;
  }

  ChatMessage? _newerMessage(ChatMessage? first, ChatMessage? second) {
    if (first == null) return second;
    if (second == null) return first;
    if (first.msgId != second.msgId) {
      return first.msgId > second.msgId ? first : second;
    }
    return first.createdTime >= second.createdTime ? first : second;
  }

  int _latestActivityTime(int first, int second) {
    if (first <= 0) return second;
    if (second <= 0) return first;
    return first > second ? first : second;
  }
}
