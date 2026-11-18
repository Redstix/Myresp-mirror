import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/contact_tools_models.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/xy_api_client.dart';
import 'package:my_resp/state/contact_tools_controller.dart';
import 'package:my_resp/state/conversation_controller.dart' show LoadStatus;

/// 用假宿主隔离验证 ContactToolsController：无仓库/自我添加的安全降级、
/// 建群成员数本地校验、reset 清零状态与列表。
void main() {
  ChatRepository repositoryThatRejectsHttp() {
    final client = MockClient((request) async {
      fail('unexpected HTTP call to ${request.url}');
    });
    return ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
    );
  }

  test('searchContacts is a no-op without a repository', () async {
    final controller = ContactToolsController(host: _FakeContactToolsHost());
    addTearDown(controller.dispose);

    await controller.searchContacts('foo');

    expect(controller.contactSearchStatus, LoadStatus.idle);
    expect(controller.contactSearchResponse, isNull);
  });

  test('sendFriendRequest rejects self and non-positive ids', () async {
    final controller = ContactToolsController(
      host: _FakeContactToolsHost()..currentUserId = 7,
    );
    addTearDown(controller.dispose);

    expect(await controller.sendFriendRequest(7), isFalse);
    expect(await controller.sendFriendRequest(0), isFalse);
    expect(controller.friendRequestActionStatus, LoadStatus.idle);
  });

  test('createMultiPersonGroup needs at least two members', () async {
    final controller = ContactToolsController(
      host: _FakeContactToolsHost()
        ..currentUserId = 7
        ..repository = repositoryThatRejectsHttp(),
    );
    addTearDown(controller.dispose);

    final ok = await controller.createMultiPersonGroup(
      name: 'Solo',
      memberIds: const [],
    );

    expect(ok, isFalse);
    expect(controller.contactToolsError, '群聊至少需要 2 名成员');
    expect(controller.groupCreateStatus, LoadStatus.idle);
  });

  test('reset clears status, message and pending requests', () {
    final controller = ContactToolsController(host: _FakeContactToolsHost());
    addTearDown(controller.dispose);
    controller.contactToolsMessage = '好友申请已发送';
    controller.friendRequestActionStatus = LoadStatus.loading;
    controller.friendRequests.add(_friendRequest());

    controller.reset();

    expect(controller.contactToolsMessage, isNull);
    expect(controller.friendRequestActionStatus, LoadStatus.idle);
    expect(controller.friendRequests, isEmpty);
  });
}

FriendRequestEntry _friendRequest() {
  return const FriendRequestEntry(
    combinedId: '3_7',
    id: 'req-1',
    sourceId: 3,
    sourceName: 'Teacher',
    targetId: 7,
    targetName: 'Self',
    createdDate: 1777868613656,
    statusCode: 0,
    msg: 'hello',
    success: false,
    deleted: false,
    read: false,
  );
}

class _FakeContactToolsHost implements ContactToolsHost {
  @override
  ChatRepository? repository;
  @override
  int currentUserId = 0;

  @override
  ChatThread mergeCreatedGroup(
    CreateGroupResult result,
    Iterable<int> memberIds,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<void> selectThread(ChatThread thread) async {}

  @override
  Future<void> loadBootstrap() async {}
}
