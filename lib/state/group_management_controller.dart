import 'package:flutter/foundation.dart';

import '../core/xy_exception.dart';
import '../data/chat_repository.dart';
import '../data/contact_tools_models.dart';
import '../data/models.dart';
import '../data/user_token_client.dart';
import 'contact_search_controller.dart';
import 'conversation_controller.dart' show LoadStatus;

abstract interface class GroupManagementHost {
  ChatRepository? get repository;
  int get currentUserId;
  int get selectionVersion;

  GroupInfo? groupFor(SessionRef session);
  bool isCurrentSelection(SessionRef session, int selectionVersion);

  void applyGroupUpdate(
    SessionRef session, {
    required String name,
    Iterable<int> joinedMemberIds,
    Iterable<int> removedMemberIds,
  });

  Future<void> removeGroupSession(SessionRef session);
  Future<void> refreshBootstrapQuietly();
}

class GroupManagementController extends ChangeNotifier {
  GroupManagementController({required GroupManagementHost host}) : _host = host;

  final GroupManagementHost _host;

  LoadStatus status = LoadStatus.idle;
  String? error;
  String? message;

  bool get busy => status == LoadStatus.loading;

  bool isOwner(GroupInfo group) => group.creator == _host.currentUserId;

  ContactSearchController createContactSearchController({int pageSize = 10}) {
    return ContactSearchController(
      loader: _fetchContactSearchPage,
      errorMapper: _messageFrom,
      defaultPageSize: pageSize,
    );
  }

  Future<ContactSearchResponse> _fetchContactSearchPage(
    String keywords, {
    required int page,
    required int size,
  }) async {
    final repository = _host.repository;
    final query = keywords.trim();
    if (repository == null) throw StateError('当前账号尚未就绪');
    if (query.isEmpty) {
      throw ArgumentError.value(keywords, 'keywords', '搜索关键词不能为空');
    }
    return repository.searchContacts(query, page: page, size: size);
  }

  Future<bool> renameGroup(SessionRef session, String name) {
    return _updateGroup(session, name: name);
  }

  Future<bool> addMembers(SessionRef session, Iterable<int> memberIds) {
    final group = _host.groupFor(session);
    if (group == null) return Future.value(false);
    return _updateGroup(session, name: group.name, joinedMemberIds: memberIds);
  }

  Future<bool> removeMembers(SessionRef session, Iterable<int> memberIds) {
    final group = _host.groupFor(session);
    if (group == null) return Future.value(false);
    return _updateGroup(session, name: group.name, removedMemberIds: memberIds);
  }

  Future<bool> _updateGroup(
    SessionRef session, {
    required String name,
    Iterable<int> joinedMemberIds = const [],
    Iterable<int> removedMemberIds = const [],
  }) async {
    final repository = _host.repository;
    final group = _host.groupFor(session);
    final trimmedName = name.trim();
    if (repository == null || group == null || trimmedName.isEmpty || busy) {
      return false;
    }
    final activeIds = group.activeMembers
        .map((member) => member.userId)
        .toSet();
    final joined = joinedMemberIds
        .where(
          (id) =>
              id > 0 && id != _host.currentUserId && !activeIds.contains(id),
        )
        .toSet();
    final removed = removedMemberIds
        .where(
          (id) => id > 0 && id != _host.currentUserId && activeIds.contains(id),
        )
        .toSet();
    if (trimmedName == group.name && joined.isEmpty && removed.isEmpty) {
      return false;
    }

    final selectionVersion = _host.selectionVersion;
    _begin();
    try {
      await repository.updateChatGroup(
        groupId: session.id,
        name: trimmedName,
        joinedMemberIds: joined,
        removedMemberIds: removed,
      );
      if (!_isCurrent(repository, session, selectionVersion)) {
        _finishStale();
        return false;
      }
      _host.applyGroupUpdate(
        session,
        name: trimmedName,
        joinedMemberIds: joined,
        removedMemberIds: removed,
      );
      status = LoadStatus.idle;
      message = joined.isNotEmpty
          ? '群成员已添加'
          : removed.isNotEmpty
          ? '群成员已移除'
          : '群名称已更新';
      notifyListeners();
      await _host.refreshBootstrapQuietly();
      return true;
    } catch (exception) {
      if (_host.repository != repository) return false;
      status = LoadStatus.failed;
      error = _messageFrom(exception);
      notifyListeners();
      return false;
    }
  }

  Future<bool> leaveOrDissolve(
    SessionRef session, {
    required bool syncDeleteHistory,
  }) async {
    final repository = _host.repository;
    final group = _host.groupFor(session);
    if (repository == null || group == null || busy) return false;
    final selectionVersion = _host.selectionVersion;
    final owner = isOwner(group);
    _begin();
    try {
      if (owner) {
        await repository.deleteChatGroup(session.id, sync: syncDeleteHistory);
      } else {
        await repository.quitChatGroup(session.id);
      }
      if (!_isCurrent(repository, session, selectionVersion)) {
        _finishStale();
        return false;
      }
      await _host.removeGroupSession(session);
      status = LoadStatus.idle;
      message = owner ? '群聊已解散' : '已退出群聊';
      notifyListeners();
      await _host.refreshBootstrapQuietly();
      return true;
    } catch (exception) {
      if (_host.repository != repository) return false;
      status = LoadStatus.failed;
      error = _messageFrom(exception);
      notifyListeners();
      return false;
    }
  }

  void clearFeedback() {
    error = null;
    message = null;
    if (status == LoadStatus.failed) status = LoadStatus.idle;
    notifyListeners();
  }

  void reset() {
    status = LoadStatus.idle;
    error = null;
    message = null;
  }

  void _begin() {
    status = LoadStatus.loading;
    error = null;
    message = null;
    notifyListeners();
  }

  bool _isCurrent(
    ChatRepository repository,
    SessionRef session,
    int selectionVersion,
  ) {
    return _host.repository == repository &&
        _host.isCurrentSelection(session, selectionVersion);
  }

  void _finishStale() {
    status = LoadStatus.idle;
    error = null;
    message = null;
    notifyListeners();
  }

  String _messageFrom(Object exception) {
    if (exception is UserTokenException) return exception.message;
    if (exception is XYApiException) return exception.toString();
    return exception.toString();
  }
}
