import 'package:flutter/foundation.dart';

import '../core/xy_exception.dart';
import '../data/chat_repository.dart';
import '../data/contact_tools_models.dart';
import '../data/models.dart';
import '../data/user_token_client.dart';
import 'contact_search_controller.dart';
import 'conversation_controller.dart' show LoadStatus;

/// [ContactToolsController] 依赖、但仍由 [AppController] 拥有的跨领域能力：
/// 当前仓库与用户、把新建群并入启动数据、选中会话、重载启动数据。
///
/// 线程列表/启动数据的改写归启动域所有（当前在 [AppController]，待
/// `BootstrapController` 抽出后迁移），联系人工具只通过本接口委托这些动作。
abstract interface class ContactToolsHost {
  /// 当前账号的仓库；账号未就绪时为 null。
  ChatRepository? get repository;

  /// 当前登录用户的 id（无会话时为 0）。
  int get currentUserId;

  /// 把新建群并入启动数据并返回对应线程。
  ChatThread mergeCreatedGroup(
    CreateGroupResult result,
    Iterable<int> memberIds,
  );

  /// 选中指定会话线程。
  Future<void> selectThread(ChatThread thread);

  /// 重新加载启动数据（同意好友后刷新联系人/会话）。
  Future<void> loadBootstrap();
}

/// 联系人工具领域的聚焦控制器：联系人搜索、好友申请的拉取/发送/同意、
/// 多人建群。共享上下文与跨域改写通过 [ContactToolsHost] 委托给宿主。
class ContactToolsController extends ChangeNotifier {
  ContactToolsController({required ContactToolsHost host}) : _host = host {
    contactSearch = createContactSearchController();
    contactSearch.addListener(_forwardContactSearchNotification);
  }

  final ContactToolsHost _host;

  late final ContactSearchController contactSearch;

  LoadStatus get contactSearchStatus => contactSearch.status;
  ContactSearchResponse? get contactSearchResponse => contactSearch.response;

  LoadStatus friendRequestsStatus = LoadStatus.idle;
  LoadStatus friendRequestActionStatus = LoadStatus.idle;
  LoadStatus groupCreateStatus = LoadStatus.idle;
  String? contactToolsError;
  String? contactToolsMessage;
  final List<FriendRequestEntry> friendRequests = [];

  ContactSearchController createContactSearchController({int pageSize = 10}) {
    return ContactSearchController(
      loader: fetchContactSearchPage,
      errorMapper: _messageFrom,
      defaultPageSize: pageSize,
    );
  }

  /// 无 UI 状态的共享搜索请求入口，供多个独立 [ContactSearchController] 复用。
  Future<ContactSearchResponse> fetchContactSearchPage(
    String keywords, {
    required int page,
    required int size,
  }) async {
    final repository = _host.repository;
    final query = keywords.trim();
    if (repository == null) {
      throw StateError('当前账号尚未就绪');
    }
    if (query.isEmpty) {
      throw ArgumentError.value(keywords, 'keywords', '搜索关键词不能为空');
    }
    return repository.searchContacts(query, page: page, size: size);
  }

  Future<void> searchContacts(
    String keywords, {
    int page = 0,
    int size = 10,
  }) async {
    final repository = _host.repository;
    final query = keywords.trim();
    if (repository == null || query.isEmpty) return;

    contactToolsError = null;
    contactToolsMessage = null;
    await contactSearch.search(query, initialPage: page, size: size);
  }

  Future<bool> sendFriendRequest(int userId) async {
    final repository = _host.repository;
    if (repository == null || userId <= 0 || userId == _host.currentUserId) {
      return false;
    }

    friendRequestActionStatus = LoadStatus.loading;
    contactToolsError = null;
    contactToolsMessage = null;
    notifyListeners();

    try {
      final requests = await repository.sendFriendRequest(userId);
      _mergeFriendRequests(requests);
      friendRequestActionStatus = LoadStatus.idle;
      contactToolsMessage = '好友申请已发送';
      notifyListeners();
      return true;
    } catch (error) {
      friendRequestActionStatus = LoadStatus.failed;
      contactToolsError = _messageFrom(error);
      notifyListeners();
      return false;
    }
  }

  Future<void> loadFriendRequests({bool quiet = false}) async {
    final repository = _host.repository;
    if (repository == null) return;

    if (!quiet) {
      friendRequestsStatus = LoadStatus.loading;
      contactToolsError = null;
      contactToolsMessage = null;
      notifyListeners();
    }

    try {
      final response = await repository.getFriendRequests(isAll: true);
      friendRequests
        ..clear()
        ..addAll(response.requests);
      friendRequests.sort((a, b) => b.createdDate.compareTo(a.createdDate));
      friendRequestsStatus = LoadStatus.idle;
      notifyListeners();
    } catch (error) {
      friendRequestsStatus = LoadStatus.failed;
      contactToolsError = _messageFrom(error);
      notifyListeners();
    }
  }

  Future<bool> agreeFriendRequest(FriendRequestEntry request) async {
    final repository = _host.repository;
    if (repository == null || !request.canAgree(_host.currentUserId)) {
      return false;
    }

    friendRequestActionStatus = LoadStatus.loading;
    contactToolsError = null;
    contactToolsMessage = null;
    notifyListeners();

    try {
      final updated = await repository.agreeFriendRequest(request.id);
      _mergeFriendRequests([
        updated.id.isNotEmpty
            ? updated
            : request.copyWith(statusCode: FriendRequestStatus.verified.code),
      ]);
      friendRequestActionStatus = LoadStatus.idle;
      contactToolsMessage = '已同意好友申请';
      notifyListeners();
      await _host.loadBootstrap();
      return true;
    } catch (error) {
      friendRequestActionStatus = LoadStatus.failed;
      contactToolsError = _messageFrom(error);
      notifyListeners();
      return false;
    }
  }

  Future<bool> createMultiPersonGroup({
    required String name,
    required Iterable<int> memberIds,
  }) async {
    final repository = _host.repository;
    final trimmed = name.trim();
    if (repository == null || trimmed.isEmpty) return false;
    final members = {_host.currentUserId, ...memberIds.where((id) => id > 0)};
    if (members.length < 2) {
      contactToolsError = '群聊至少需要 2 名成员';
      notifyListeners();
      return false;
    }

    groupCreateStatus = LoadStatus.loading;
    contactToolsError = null;
    contactToolsMessage = null;
    notifyListeners();

    try {
      final created = await repository.createChatGroup(
        name: trimmed,
        memberIds: members,
      );
      final thread = _host.mergeCreatedGroup(created, members);
      groupCreateStatus = LoadStatus.idle;
      contactToolsMessage = '群聊创建成功';
      notifyListeners();
      await _host.selectThread(thread);
      return true;
    } catch (error) {
      groupCreateStatus = LoadStatus.failed;
      contactToolsError = _messageFrom(error);
      notifyListeners();
      return false;
    }
  }

  void _mergeFriendRequests(Iterable<FriendRequestEntry> incoming) {
    final byId = {
      for (final request in friendRequests)
        if (request.id.isNotEmpty) request.id: request,
    };
    final byCombined = {
      for (final request in friendRequests)
        if (request.id.isEmpty && request.combinedId.isNotEmpty)
          request.combinedId: request,
    };

    for (final request in incoming) {
      if (request.id.isNotEmpty) {
        byId[request.id] = request;
      } else if (request.combinedId.isNotEmpty) {
        byCombined[request.combinedId] = request;
      }
    }

    friendRequests
      ..clear()
      ..addAll(byId.values)
      ..addAll(byCombined.values);
    friendRequests.sort((a, b) => b.createdDate.compareTo(a.createdDate));
  }

  /// 账号切换 / 登出时清空联系人工具状态。与原 `_clearContactToolsState`
  /// 行为一致：清零状态与列表，**不**触发通知（调用方随后会统一 notify）。
  void reset() {
    contactSearch.reset(notify: false);
    friendRequestsStatus = LoadStatus.idle;
    friendRequestActionStatus = LoadStatus.idle;
    groupCreateStatus = LoadStatus.idle;
    contactToolsError = null;
    contactToolsMessage = null;
    friendRequests.clear();
  }

  void _forwardContactSearchNotification() => notifyListeners();

  @override
  void dispose() {
    contactSearch.removeListener(_forwardContactSearchNotification);
    contactSearch.dispose();
    super.dispose();
  }

  String _messageFrom(Object error) {
    if (error is UserTokenException) return error.message;
    if (error is XYApiException) return error.toString();
    return error.toString();
  }
}
