import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/app_logger.dart';
import '../core/xy_exception.dart';
import '../data/bootstrap_data.dart';
import '../data/contact_tools_models.dart';
import '../data/models.dart';
import '../data/user_token_client.dart';
import 'chat_session_scope.dart';
import 'conversation_controller.dart' show LoadStatus;

/// [BootstrapController] 依赖、但归协调器 [AppController] 的跨领域回调。
///
/// 启动数据载入后的「账号资料更新」属认证域、「恢复选中线程」属选择/协调域、
/// 「清理发送者补全失败标记」属会话域——都通过本接口委托回宿主，使启动域
/// 自身只关注线程列表 / 联系人目录 / 启动状态。
abstract interface class BootstrapHost {
  /// 启动数据应用后更新当前账号资料（昵称 / 学校 / 头像）。
  Future<void> onBootstrapApplied(UserInfo? currentUser);

  /// 恢复上次选中的会话线程（选择与轮询属协调器职责）。
  Future<void> restoreSelectedThread();

  /// 重新载入启动数据时，清理发送者资料补全失败标记。
  void clearSenderProfileLookupFailures();
}

/// 启动数据领域的聚焦控制器：拉取/缓存启动数据、线程列表与联系人目录的查询，
/// 以及线程的局部更新 / 重排 / 还原与新建群并入。共享的仓库与选中线程来自
/// [ChatSessionScope]，跨域副作用通过 [BootstrapHost] 委托给协调器。
class BootstrapController extends ChangeNotifier {
  BootstrapController({
    required ChatSessionScope scope,
    required BootstrapHost host,
  }) : _scope = scope,
       _host = host;

  final ChatSessionScope _scope;
  final BootstrapHost _host;

  BootstrapData? bootstrapData;
  LoadStatus bootstrapStatus = LoadStatus.idle;
  String? bootstrapError;

  UserInfo? get currentUser => bootstrapData?.currentUser;

  List<ChatThread> get threads => bootstrapData?.threads ?? const [];

  Map<int, ContactProfile> get contactDirectory =>
      bootstrapData?.contactDirectory ?? const {};

  bool get hasBootstrap => bootstrapData != null;

  GroupInfo? groupFor(SessionRef session) => bootstrapData?.groupFor(session);

  Future<void> loadBootstrap({bool cacheFirst = true}) async {
    final repository = _scope.repository;
    if (repository == null) return;

    final cached = cacheFirst ? await repository.getCachedBootstrap() : null;
    if (cached != null && _scope.repository == repository) {
      bootstrapData = cached;
      bootstrapStatus = LoadStatus.idle;
      bootstrapError = null;
      _host.clearSenderProfileLookupFailures();
      await _host.onBootstrapApplied(cached.currentUser);
      notifyListeners();
      await _host.restoreSelectedThread();
      unawaited(refreshBootstrapQuietly());
      return;
    }

    bootstrapStatus = LoadStatus.loading;
    bootstrapError = null;
    _host.clearSenderProfileLookupFailures();
    notifyListeners();

    try {
      bootstrapData = await repository.bootstrap();
      bootstrapStatus = LoadStatus.idle;
      await _host.onBootstrapApplied(bootstrapData?.currentUser);
      notifyListeners();
      await _host.restoreSelectedThread();
    } catch (error) {
      bootstrapStatus = LoadStatus.failed;
      bootstrapError = _messageFrom(error);
      notifyListeners();
    }
  }

  Future<void> refreshBootstrapQuietly() async {
    final repository = _scope.repository;
    if (repository == null) return;

    try {
      final refreshed = await repository.bootstrap();
      if (_scope.repository != repository) return;
      final currentSelected = _scope.selectedThread;
      bootstrapData = refreshed;
      if (currentSelected != null) {
        _scope.selectedThread = refreshed.threads
            .where((thread) => thread.session == currentSelected.session)
            .firstOrNull;
      }
      notifyListeners();
    } catch (error, stackTrace) {
      AppLogger.realtime(
        'Quiet bootstrap refresh failed',
        error: error,
        stackTrace: stackTrace,
      );
      // Realtime refresh is opportunistic; the existing polling and manual
      // refresh paths keep the UI recoverable when push-side refresh fails.
    }
  }

  void updateThread(
    SessionRef session,
    ChatThread Function(ChatThread thread) update, {
    required bool resort,
  }) {
    final data = bootstrapData;
    if (data == null) return;

    final updatedThreads = [
      for (final thread in data.threads)
        if (thread.session == session) update(thread) else thread,
    ];
    if (resort) {
      updatedThreads.sort(_compareThreads);
    }
    bootstrapData = data.copyWith(
      threads: List<ChatThread>.unmodifiable(updatedThreads),
    );
    final selected = _scope.selectedThread;
    if (selected != null && selected.session == session) {
      _scope.selectedThread = update(selected);
    }
  }

  void restoreThreadState(List<ChatThread> threads, ChatThread? selected) {
    final data = bootstrapData;
    if (data != null) {
      bootstrapData = data.copyWith(
        threads: List<ChatThread>.unmodifiable(threads),
      );
    }
    _scope.selectedThread = selected;
  }

  void mergeContactProfiles(List<ContactProfile> profiles) {
    final data = bootstrapData;
    if (data == null) return;
    bootstrapData = data.mergeContactProfiles(profiles);
  }

  void applyGroupUpdate(
    SessionRef session, {
    required String name,
    Iterable<int> joinedMemberIds = const [],
    Iterable<int> removedMemberIds = const [],
  }) {
    final data = bootstrapData;
    if (data == null || session.type != SessionType.group) return;
    final existing = data.groupFor(session);
    if (existing == null) return;

    final removed = removedMemberIds.where((id) => id > 0).toSet();
    final joined = joinedMemberIds
        .where((id) => id > 0 && !removed.contains(id))
        .toSet();
    final members = <GroupMember>[
      for (final member in existing.members)
        if (!removed.contains(member.userId)) member,
    ];
    final knownIds = members.map((member) => member.userId).toSet();
    for (final userId in joined) {
      if (!knownIds.add(userId)) continue;
      members.add(
        GroupMember(userId: userId, joinTime: 0, leaveTime: 0, status: 'OK'),
      );
    }
    final updatedGroup = existing.copyWith(
      name: name.trim().isEmpty ? existing.name : name.trim(),
      members: List.unmodifiable(members),
    );
    final memberCount = updatedGroup.activeMembers.length;
    final groups = [
      for (final group in data.groups.groups)
        if (group.id == session.id) updatedGroup else group,
    ];
    final threads = [
      for (final thread in data.threads)
        if (thread.session == session)
          thread.copyWith(title: updatedGroup.name, membersCount: memberCount)
        else
          thread,
    ];
    bootstrapData = data.copyWith(
      groups: GroupsResponse(groups: List.unmodifiable(groups)),
      threads: List.unmodifiable(threads),
    );
    final selected = _scope.selectedThread;
    if (selected?.session == session) {
      _scope.selectedThread = selected!.copyWith(
        title: updatedGroup.name,
        membersCount: memberCount,
      );
    }
    notifyListeners();
  }

  void removeGroup(SessionRef session) {
    final data = bootstrapData;
    if (data == null || session.type != SessionType.group) return;
    bootstrapData = data.copyWith(
      groups: GroupsResponse(
        groups: List.unmodifiable(
          data.groups.groups.where((group) => group.id != session.id),
        ),
      ),
      threads: List.unmodifiable(
        data.threads.where((thread) => thread.session != session),
      ),
    );
    if (_scope.selectedThread?.session == session) {
      _scope.clearSelection();
    }
    notifyListeners();
  }

  ChatThread mergeCreatedGroup(
    CreateGroupResult result,
    Iterable<int> memberIds,
  ) {
    final data = bootstrapData;
    final group = result.toGroupInfo(
      type: chatGroupMenuType,
      memberIds: memberIds,
    );
    final thread = ChatThread(
      session: group.session,
      title: group.name.isEmpty ? '群聊 ${group.id}' : group.name,
      subtitle: group.type,
      avatarUrl: result.avatar,
      membersCount: group.activeMembers.length,
      lastActivityTime: result.createAt,
    );

    if (data == null) return thread;

    final groups = [
      for (final item in data.groups.groups)
        if (item.id != group.id) item,
      group,
    ];
    final threads = [
      for (final item in data.threads)
        if (item.session != thread.session) item,
      thread,
    ]..sort(_compareThreads);
    bootstrapData = data.copyWith(
      groups: GroupsResponse(groups: List.unmodifiable(groups)),
      threads: List.unmodifiable(threads),
    );
    return thread;
  }

  int _compareThreads(ChatThread a, ChatThread b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    final activityCompare = b.lastActivityTime.compareTo(a.lastActivityTime);
    if (activityCompare != 0) return activityCompare;
    if (a.isGroup != b.isGroup) return a.isGroup ? -1 : 1;
    return a.title.compareTo(b.title);
  }

  String _messageFrom(Object error) {
    if (error is UserTokenException) return error.message;
    if (error is XYApiException) return error.toString();
    return error.toString();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    if (!iterator.moveNext()) return null;
    return iterator.current;
  }
}
