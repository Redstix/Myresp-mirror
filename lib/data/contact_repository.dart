import '../core/auth_session.dart';
import 'contact_tools_models.dart';
import 'models.dart';
import 'xy_api_client.dart';

/// 联系人与会话设置相关操作：好友搜索/申请、建群、置顶与免打扰。
class ContactRepository {
  ContactRepository(this._api);

  final XYApiClient _api;

  AuthSession get session => _api.session;

  Future<int> setThreadPinned(SessionRef session, bool pinned) {
    return _api.setSessionPinned(session, pinned);
  }

  Future<void> setThreadMuted(SessionRef session, bool muted) {
    return _api.setSessionMuted(session, muted);
  }

  Future<List<ContactProfile>> getContactProfiles(Iterable<int> userIds) {
    return _api.getSpecificContacts(userIds);
  }

  Future<ContactSearchResponse> searchContacts(
    String keywords, {
    int page = 0,
    int size = 10,
  }) {
    return _api.searchContacts(keywords, page: page, size: size);
  }

  Future<List<FriendRequestEntry>> sendFriendRequest(int friendId) {
    return _api.sendFriendRequest(friendId);
  }

  Future<FriendRequestListResponse> getFriendRequests({
    int lastTime = -1,
    bool isAll = true,
  }) {
    return _api.getFriendRequests(lastTime: lastTime, isAll: isAll);
  }

  Future<FriendRequestEntry> agreeFriendRequest(String requestId) {
    return _api.agreeFriendRequest(requestId);
  }

  Future<CreateGroupResult> createChatGroup({
    required String name,
    required Iterable<int> memberIds,
    String type = chatGroupMenuType,
    int groupType = defaultCreateGroupType,
  }) {
    final members = {session.userId, ...memberIds.where((id) => id > 0)};
    return _api.createChatGroup(
      name: name,
      type: type,
      groupType: groupType,
      memberIds: members,
    );
  }

  Future<void> updateChatGroup({
    required int groupId,
    required String name,
    Iterable<int> joinedMemberIds = const [],
    Iterable<int> removedMemberIds = const [],
  }) {
    return _api.updateChatGroup(
      groupId: groupId,
      name: name,
      joinedMemberIds: joinedMemberIds,
      removedMemberIds: removedMemberIds,
    );
  }

  Future<void> deleteChatGroup(int groupId, {required bool sync}) {
    return _api.deleteChatGroup(groupId, sync: sync);
  }

  Future<void> quitChatGroup(int groupId) {
    return _api.quitChatGroup(groupId);
  }
}
