import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/contact_tools_models.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/state/contact_tools_controller.dart';
import 'package:my_resp/ui/widgets/create_group_view.dart';
import 'package:my_resp/ui/widgets/friend_requests_view.dart';
import 'package:my_resp/ui/widgets/friend_search_view.dart';

const _directory = {
  3: ContactProfile(
    userId: 3,
    name: 'Teacher',
    avatar: '',
    roles: ['teacher'],
    schoolName: 'School',
    className: 'Class 1',
    remarkName: '',
  ),
  7: ContactProfile(
    userId: 7,
    name: 'Self',
    avatar: '',
    roles: ['teacher'],
    schoolName: 'School',
    className: '',
    remarkName: '',
  ),
};

void main() {
  testWidgets('friend search sends request for selected user', (tester) async {
    final controller = _ContactToolsTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestHost(
        controller: controller,
        builder: () => FriendSearchView(
          controller: controller,
          contactDirectory: _directory,
          currentUserId: 7,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, '用户 ID / 姓名'),
      '123456',
    );
    await tester.tap(find.widgetWithText(FilledButton, '搜索'));
    await tester.pump();

    expect(controller.searchedKeywords, '123456');
    expect(find.text('Remote Student'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '添加'));
    await tester.pump();

    expect(controller.sentFriendId, 123456);
  });

  testWidgets('friend requests view agrees incoming pending request', (
    tester,
  ) async {
    final controller = _ContactToolsTestController();
    controller.friendRequests.add(_friendRequest());
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestHost(
        controller: controller,
        builder: () =>
            FriendRequestsView(controller: controller, currentUserId: 7),
      ),
    );

    await tester.tap(find.widgetWithText(FilledButton, '同意'));
    await tester.pump();

    expect(controller.agreedRequestId, 'req-1');
  });

  testWidgets('create group view submits selected contacts', (tester) async {
    final controller = _ContactToolsTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestHost(
        controller: controller,
        builder: () => CreateGroupView(
          controller: controller,
          contactDirectory: _directory,
          currentUserId: 7,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, '群聊名称'),
      'Study Group',
    );
    await tester.tap(find.text('Teacher'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '创建群聊'));
    await tester.pump();

    expect(controller.createdGroupName, 'Study Group');
    expect(controller.createdMemberIds, {3});
  });

  testWidgets('create group view selects users from global search', (
    tester,
  ) async {
    final controller = _ContactToolsTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestHost(
        controller: controller,
        builder: () => CreateGroupView(
          controller: controller,
          contactDirectory: _directory,
          currentUserId: 7,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, '群聊名称'),
      'Global Group',
    );
    await tester.tap(find.text('Teacher'));
    await tester.pump();
    await tester.tap(find.text('全局用户'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, '搜索全局用户 ID / 姓名'),
      '123456',
    );
    await tester.tap(find.widgetWithText(FilledButton, '搜索'));
    await tester.pumpAndSettle();

    expect(find.text('Remote Student'), findsOneWidget);
    await tester.tap(find.text('Remote Student'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '创建群聊'));
    await tester.pump();

    expect(controller.createdGroupName, 'Global Group');
    expect(controller.createdMemberIds, {3, 123456});
  });
}

class _TestHost extends StatelessWidget {
  const _TestHost({required this.controller, required this.builder});

  final ContactToolsController controller;
  final Widget Function() builder;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => Scaffold(body: builder()),
      ),
    );
  }
}

class _ContactToolsTestController extends ContactToolsController {
  _ContactToolsTestController() : super(host: _StubContactToolsHost());

  String? searchedKeywords;
  int? sentFriendId;
  String? agreedRequestId;
  String? createdGroupName;
  Set<int>? createdMemberIds;

  @override
  Future<void> searchContacts(String keywords, {int page = 0, int size = 10}) {
    return contactSearch.search(keywords, initialPage: page, size: size);
  }

  @override
  Future<ContactSearchResponse> fetchContactSearchPage(
    String keywords, {
    required int page,
    required int size,
  }) async {
    searchedKeywords = keywords.trim();
    return const ContactSearchResponse(
      content: [
        ContactSearchResult(
          id: 123456,
          name: 'Remote Student',
          column1: 'Remote School',
          column2: 'Class 2',
          column3: '',
          roles: ['student'],
        ),
      ],
      hasNext: false,
      number: 0,
      numberOfElements: 1,
      totalElements: 1,
    );
  }

  @override
  Future<bool> sendFriendRequest(int userId) async {
    sentFriendId = userId;
    return true;
  }

  @override
  Future<bool> agreeFriendRequest(FriendRequestEntry request) async {
    agreedRequestId = request.id;
    return true;
  }

  @override
  Future<bool> createMultiPersonGroup({
    required String name,
    required Iterable<int> memberIds,
  }) async {
    createdGroupName = name.trim();
    createdMemberIds = memberIds.toSet();
    return false;
  }
}

class _StubContactToolsHost implements ContactToolsHost {
  @override
  ChatRepository? get repository => null;

  @override
  int get currentUserId => 7;

  @override
  ChatThread mergeCreatedGroup(
    CreateGroupResult result,
    Iterable<int> memberIds,
  ) => throw UnimplementedError();

  @override
  Future<void> selectThread(ChatThread thread) async {}

  @override
  Future<void> loadBootstrap() async {}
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
