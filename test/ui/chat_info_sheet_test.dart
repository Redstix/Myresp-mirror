import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/xy_constants.dart';
import 'package:my_resp/data/bootstrap_data.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/state/app_controller.dart';
import 'package:my_resp/ui/widgets/chat_info_sheet.dart';
import 'package:my_resp/ui/widgets/message_type_filter.dart';

void main() {
  testWidgets('chat info sheet separates settings messages and members', (
    tester,
  ) async {
    final controller = _ChatInfoTestController()..seed();

    await tester.pumpWidget(_TestApp(controller: controller));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('置顶会话'), findsOneWidget);
    expect(find.text('免打扰'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('消息'), findsOneWidget);
    expect(find.text('成员'), findsOneWidget);
    expect(find.text('按日期定位'), findsNothing);

    await tester.tap(find.text('消息'));
    await tester.pumpAndSettle();
    expect(find.text('按日期定位'), findsOneWidget);
    expect(find.text('图片消息'), findsOneWidget);
    expect(find.text('[图片]'), findsNothing);
    expect(find.textContaining('hello text'), findsNothing);

    await tester.tap(find.text('成员'));
    await tester.pumpAndSettle();
    expect(find.text('Teacher One'), findsOneWidget);
    expect(find.text('Student Two'), findsOneWidget);
    expect(find.text('添加成员'), findsOneWidget);
    expect(find.text('修改群名称'), findsOneWidget);
    expect(find.text('移除成员'), findsOneWidget);
    expect(find.text('解散群聊'), findsOneWidget);
  });

  testWidgets('chat info switches call controller actions', (tester) async {
    final controller = _ChatInfoTestController()..seed();

    await tester.pumpWidget(_TestApp(controller: controller));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('置顶会话'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('免打扰'));
    await tester.pumpAndSettle();

    expect(controller.lastPinnedValue, isTrue);
    expect(controller.lastMutedValue, isTrue);
  });

  testWidgets('direct chat does not show member section', (tester) async {
    final controller = _ChatInfoTestController()..seedDirect();

    await tester.pumpWidget(_TestApp(controller: controller));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsOneWidget);
    expect(find.text('消息'), findsOneWidget);
    expect(find.text('成员'), findsNothing);
  });

  testWidgets('compact member section uses bottom action row', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = _ChatInfoTestController()..seed();

    await tester.pumpWidget(_TestApp(controller: controller));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('成员'));
    await tester.pumpAndSettle();

    expect(find.text('改群名'), findsOneWidget);
    expect(find.text('移除'), findsOneWidget);
    expect(find.text('解散'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dissolve confirmation keeps sync delete disabled by default', (
    tester,
  ) async {
    final controller = _ChatInfoTestController()..seed();

    await tester.pumpWidget(_TestApp(controller: controller));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('成员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('解散群聊'));
    await tester.pumpAndSettle();

    expect(find.text('同步删除群成员的该群聊天记录'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await tester.tap(find.text('取消').last);
    await tester.pumpAndSettle();
  });

  testWidgets('chat info message type entry opens type browser', (
    tester,
  ) async {
    final controller = _ChatInfoTestController()..seed();
    final browsed = <ChatMessageTypeFilter>[];

    await tester.pumpWidget(_TestApp(controller: controller, browsed: browsed));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('消息'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('图片消息'));
    await tester.pumpAndSettle();

    expect(browsed.single, ChatMessageTypeFilter.image);
    expect(find.text('置顶会话'), findsNothing);
  });

  testWidgets('chat info date picker reveals message from selected day', (
    tester,
  ) async {
    final controller = _ChatInfoTestController()
      ..seedWithOlderMessageOnPreviousDay();
    final revealed = <ChatMessage>[];

    await tester.pumpWidget(
      _TestApp(controller: controller, revealed: revealed),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('消息'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('按日期定位'));
    await tester.pumpAndSettle();
    expect(find.text('确定'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
    expect(find.text('OK'), findsNothing);
    await tester.tap(find.text('4').last);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(revealed.single.msgId, 1);
    expect(controller.loadOlderCounts, [XYConstants.maxChatHistoryPageSize]);
  });
}

class _TestApp extends StatelessWidget {
  const _TestApp({required this.controller, this.revealed, this.browsed});

  final _ChatInfoTestController controller;
  final List<ChatMessage>? revealed;
  final List<ChatMessageTypeFilter>? browsed;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () {
                showChatInfoSheet(
                  context: context,
                  controller: controller,
                  groupManagementController: controller.groupManagement,
                  reachedHistoryStart: false,
                  onLoadOlder: ({int count = 50}) async {
                    return controller.loadOlder(count: count);
                  },
                  onRevealMessage: (message) => revealed?.add(message),
                  onBrowseMessageType: (filter) => browsed?.add(filter),
                );
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    );
  }
}

class _ChatInfoTestController extends AppController {
  bool? lastPinnedValue;
  bool? lastMutedValue;
  final List<int> loadOlderCounts = [];
  final List<List<ChatMessage>> olderMessageBatches = [];

  @override
  int get currentUserId => 7;

  void seed() {
    final thread = const ChatThread(
      session: SessionRef(id: 42, type: SessionType.group),
      title: 'Class Group',
      subtitle: 'CLASS',
      avatarUrl: '',
      membersCount: 2,
    );
    selectedThread = thread;
    bootstrap.bootstrapData = BootstrapData(
      currentUser: null,
      contacts: const ContactsResponse(
        selfUsers: [],
        categories: [],
        relationships: [],
        users: [],
      ),
      groups: const GroupsResponse(
        groups: [
          GroupInfo(
            id: 42,
            type: 'CLASS',
            name: 'Class Group',
            creator: 7,
            tags: [],
            members: [
              GroupMember(userId: 3, joinTime: 1, leaveTime: 0, status: 'OK'),
              GroupMember(userId: 4, joinTime: 1, leaveTime: 0, status: 'OK'),
            ],
          ),
        ],
      ),
      contactDirectory: const {
        3: ContactProfile(
          userId: 3,
          name: 'Teacher One',
          avatar: '',
          roles: ['teacher'],
          schoolName: 'School',
          className: 'Class A',
          remarkName: '',
        ),
        4: ContactProfile(
          userId: 4,
          name: 'Student Two',
          avatar: '',
          roles: ['student'],
          schoolName: 'School',
          className: 'Class A',
          remarkName: '',
        ),
      },
      threads: [thread],
    );
    messages
      ..clear()
      ..addAll([
        _message(
          msgId: 1,
          fromId: 3,
          kind: MessageKind.groupText,
          content: 'hello text',
          createdTime: 1777868613000,
        ),
        _message(
          msgId: 2,
          fromId: 4,
          kind: MessageKind.groupImage,
          content: jsonEncode({
            'serverimg_url': 'https://files.example.test/a.png',
            'img_width': 320,
            'img_height': 240,
          }),
          createdTime: 1777868614000,
        ),
      ]);
  }

  void seedDirect() {
    const thread = ChatThread(
      session: SessionRef(id: 9, type: SessionType.single),
      title: 'Direct Friend',
      subtitle: '好友',
      avatarUrl: '',
      membersCount: 0,
    );
    selectedThread = thread;
    bootstrap.bootstrapData = const BootstrapData(
      currentUser: null,
      contacts: ContactsResponse(
        selfUsers: [],
        categories: [],
        relationships: [],
        users: [],
      ),
      groups: GroupsResponse(groups: []),
      contactDirectory: {},
      threads: [thread],
    );
    messages.clear();
  }

  void seedWithOlderMessageOnPreviousDay() {
    seed();
    olderMessageBatches.add([
      _message(
        msgId: 1,
        fromId: 3,
        kind: MessageKind.groupText,
        content: 'older selected day',
        createdTime: 1777868613000,
      ),
    ]);
    messages
      ..clear()
      ..add(
        _message(
          msgId: 2,
          fromId: 4,
          kind: MessageKind.groupText,
          content: 'newer day',
          createdTime: 1777955013000,
        ),
      );
  }

  Future<OlderMessagesLoadResult> loadOlder({int count = 50}) async {
    loadOlderCounts.add(count);
    if (olderMessageBatches.isEmpty) {
      return const OlderMessagesLoadResult(
        changed: false,
        reachedHistoryStart: true,
      );
    }
    messages.insertAll(0, olderMessageBatches.removeAt(0));
    notifyListeners();
    return const OlderMessagesLoadResult(
      changed: true,
      reachedHistoryStart: false,
    );
  }

  @override
  Future<bool> setSelectedThreadPinned(bool pinned) async {
    lastPinnedValue = pinned;
    selectedThread = selectedThread?.copyWith(pinned: pinned);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> setSelectedThreadMuted(bool muted) async {
    lastMutedValue = muted;
    selectedThread = selectedThread?.copyWith(muted: muted);
    notifyListeners();
    return true;
  }
}

ChatMessage _message({
  required int msgId,
  required int fromId,
  required MessageKind kind,
  required String content,
  required int createdTime,
}) {
  return ChatMessage(
    fromId: fromId,
    sessionId: 42,
    toId: 42,
    sessionType: SessionType.group,
    token: 'token-$msgId',
    msgId: msgId,
    kind: kind,
    typeName: kind.wireName,
    content: content,
    createdTime: createdTime,
    status: 'OK',
    extend: '',
    sendTime: createdTime,
    flag: 0,
    read: true,
  );
}
