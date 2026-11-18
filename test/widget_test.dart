import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/xy_constants.dart';
import 'package:my_resp/data/bootstrap_data.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/note_strokes.dart';
import 'package:my_resp/data/read_receipts.dart';
import 'package:my_resp/data/session_store.dart';
import 'package:my_resp/data/upload_progress.dart';
import 'package:my_resp/main.dart';
import 'package:my_resp/state/app_controller.dart';
import 'package:my_resp/state/app_controller_provider.dart';
import 'package:my_resp/state/conversation_controller_impl.dart';
import 'package:my_resp/state/conversation_providers.dart';
import 'package:my_resp/ui/media/voice_message_player.dart';
import 'package:my_resp/ui/note/note_stroke_painter.dart';
import 'package:my_resp/ui/screens/home_screen.dart';
import 'package:my_resp/ui/widgets/chat_composer.dart';
import 'package:my_resp/ui/widgets/chat_detail.dart';
import 'package:my_resp/ui/widgets/group_read_receipt_sheet.dart';
import 'package:my_resp/ui/widgets/message_bubble.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows login screen when no token is stored', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: RespApp()));
    await tester.pumpAndSettle();

    expect(find.text('响应'), findsOneWidget);
    expect(find.text('登录聊天工作台'), findsOneWidget);
    expect(find.text('账号'), findsWidgets);
    expect(find.text('用户ID'), findsWidgets);
    expect(find.text('JWT'), findsOneWidget);
    expect(find.text('从备份恢复聊天记录'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'chubowei2');
    expect(find.text('chubowei2'), findsOneWidget);

    await tester.tap(find.text('用户ID'));
    await tester.pumpAndSettle();

    expect(find.text('用户ID'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.text('JWT'));
    await tester.pumpAndSettle();

    expect(find.text('JWT令牌'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('mobile home opens chat detail and returns to thread list', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestConversationScope(
        controller: controller,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('搜索联系人或群聊'), findsOneWidget);
    expect(find.text('Math Group'), findsOneWidget);
    expect(find.text('暂无消息'), findsNothing);

    await tester.tap(find.text('Math Group'));
    await tester.pumpAndSettle();

    expect(find.text('暂无消息'), findsOneWidget);
    expect(find.text('搜索联系人或群聊'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('搜索联系人或群聊'), findsOneWidget);
    expect(find.text('Math Group'), findsOneWidget);
  });

  testWidgets('desktop home keeps thread list and empty chat pane visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestConversationScope(
        controller: controller,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('搜索联系人或群聊'), findsOneWidget);
    expect(find.text('Math Group'), findsOneWidget);
    expect(find.text('选择一个会话'), findsOneWidget);
  });

  testWidgets('account menu opens account switch sheet', (tester) async {
    final controller = _controllerWithThreads();
    controller.auth.savedAccounts = const [
      SavedAccount(
        userId: 7,
        jwt: 'jwt-7',
        displayName: 'Self',
        schoolName: 'School',
      ),
      SavedAccount(userId: 9, jwt: 'jwt-9', displayName: 'Other'),
    ];
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestConversationScope(
        controller: controller,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('切换账号'));
    await tester.pumpAndSettle();

    expect(find.text('切换账号'), findsOneWidget);
    expect(find.text('Self'), findsWidgets);
    expect(find.text('Other'), findsOneWidget);
    expect(find.text('添加账号'), findsOneWidget);
  });

  testWidgets('thread search can be cleared without losing the list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestConversationScope(
        controller: controller,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump();

    expect(find.text('没有匹配会话'), findsOneWidget);
    expect(find.text('Math Group'), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();

    expect(find.text('没有匹配会话'), findsNothing);
    expect(find.text('Math Group'), findsOneWidget);
  });

  testWidgets('thread list previews group latest sender and searches it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithThreads(
      latestMessage: _textMessage(
        fromId: 3,
        msgId: 88,
        content: 'latest update',
        createdAt: DateTime(2026, 6, 6, 9, 20),
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestConversationScope(
        controller: controller,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('Teacher: latest update'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Teacher');
    await tester.pump();

    expect(find.text('Math Group'), findsOneWidget);
    expect(find.text('没有匹配会话'), findsNothing);
  });

  testWidgets('thread list shows unread badge and emphasizes preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithThreads(
      threads: [
        ChatThread(
          session: const SessionRef(id: 42, type: SessionType.group),
          title: 'Math Group',
          subtitle: 'CLASS',
          avatarUrl: '',
          membersCount: 12,
          unreadCount: 12,
          latestMessage: _textMessage(
            fromId: 3,
            msgId: 88,
            content: 'latest update',
            createdAt: DateTime(2026, 6, 6, 9, 20),
          ),
        ),
      ],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestConversationScope(
        controller: controller,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('12'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('thread-unread-badge-12')),
      findsOneWidget,
    );
    expect(find.text('Teacher: latest update'), findsOneWidget);
  });

  testWidgets('thread filters switch between groups contacts and pinned', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithThreads(
      threads: const [
        ChatThread(
          session: SessionRef(id: 42, type: SessionType.group),
          title: 'Math Group',
          subtitle: 'CLASS',
          avatarUrl: '',
          membersCount: 12,
        ),
        ChatThread(
          session: SessionRef(id: 3, type: SessionType.single),
          title: 'Alice',
          subtitle: 'School',
          avatarUrl: '',
          membersCount: 1,
        ),
        ChatThread(
          session: SessionRef(id: 77, type: SessionType.group),
          title: 'Pinned Group',
          subtitle: 'CLUB',
          avatarUrl: '',
          membersCount: 5,
          pinned: true,
        ),
      ],
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _TestConversationScope(
        controller: controller,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    expect(find.text('全部 3'), findsOneWidget);
    expect(find.text('群聊 2'), findsOneWidget);
    expect(find.text('联系人 1'), findsOneWidget);
    expect(find.text('置顶 1'), findsOneWidget);

    await tester.tap(find.text('联系人 1'));
    await tester.pumpAndSettle();

    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Math Group'), findsNothing);
    expect(find.text('Pinned Group'), findsNothing);

    await tester.tap(find.text('群聊 2'));
    await tester.pumpAndSettle();

    expect(find.text('Math Group'), findsOneWidget);
    expect(find.text('Pinned Group'), findsOneWidget);
    expect(find.text('Alice'), findsNothing);

    await tester.ensureVisible(find.text('置顶 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('置顶 1'));
    await tester.pumpAndSettle();

    expect(find.text('Pinned Group'), findsOneWidget);
    expect(find.text('Math Group'), findsNothing);
  });

  testWidgets('image message renders through cached network image path', (
    tester,
  ) async {
    final message = _imageMessage(
      url: 'https://files.example.test/a.png',
      msgId: 99,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: MessageBubble(message: message, currentUserId: 7),
          ),
        ),
      ),
    );

    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(find.text('[图片]'), findsNothing);

    final bubble = find.descendant(
      of: find.byType(MessageBubble),
      matching: find.byType(AnimatedContainer),
    );
    expect(tester.getSize(find.byType(CachedNetworkImage)).width, 280);
    expect(tester.getSize(bubble).width, lessThan(300));
  });

  testWidgets('portrait image message keeps a narrow thumbnail', (
    tester,
  ) async {
    final message = _imageMessage(
      url: 'https://files.example.test/portrait.png',
      msgId: 100,
      width: 1080,
      height: 1920,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: MessageBubble(message: message, currentUserId: 7),
          ),
        ),
      ),
    );

    final imageSize = tester.getSize(find.byType(CachedNetworkImage));
    final bubble = find.descendant(
      of: find.byType(MessageBubble),
      matching: find.byType(AnimatedContainer),
    );

    expect(imageSize.width, closeTo(202.5, 0.1));
    expect(imageSize.height, 360);
    expect(tester.getSize(bubble).width, lessThan(220));
  });

  testWidgets('small image message bubble stays compact', (tester) async {
    final message = _imageMessage(
      url: 'https://files.example.test/small.png',
      msgId: 102,
      width: 80,
      height: 80,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: MessageBubble(message: message, currentUserId: 7),
          ),
        ),
      ),
    );

    final imageSize = tester.getSize(find.byType(CachedNetworkImage));
    final bubble = find.descendant(
      of: find.byType(MessageBubble),
      matching: find.byType(AnimatedContainer),
    );

    expect(imageSize.width, 88);
    expect(imageSize.height, 88);
    expect(tester.getSize(bubble).width, lessThan(110));
  });

  testWidgets('note message bubble shows thumbnail instead of stroke canvas', (
    tester,
  ) async {
    final message = _noteMessage(
      url: 'https://files.example.test/note.png',
      msgId: 103,
      strokesJson:
          '{"version":1,"canvasWidth":240,"canvasHeight":320,'
          '"strokes":[{"color":4278190080,"width":4,'
          '"points":[{"x":1,"y":2},{"x":3,"y":4}]}]}',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: MessageBubble(message: message, currentUserId: 7),
          ),
        ),
      ),
    );

    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(_noteStrokePaints(), findsNothing);
    expect(find.textContaining('笔记 #'), findsOneWidget);
  });

  testWidgets('note message tap opens editor with loaded strokes', (
    tester,
  ) async {
    final message = _noteMessage(
      url: 'https://files.example.test/note.png',
      msgId: 104,
      strokesJson:
          '{"version":1,"canvasWidth":240,"canvasHeight":320,'
          '"strokes":[{"color":4278190080,"width":4,'
          '"points":[{"x":1,"y":2},{"x":80,"y":90}]}]}',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: MessageBubble(
              message: message,
              currentUserId: 7,
              noteStrokeLoader: (payload) async =>
                  NoteStrokeDocument.tryParse(payload.noteStrokesJson),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.textContaining('编辑'));
    await tester.pumpAndSettle();

    expect(find.text('笔记'), findsOneWidget);
    expect(find.byTooltip('发送'), findsOneWidget);
    expect(_noteStrokePaints(), findsOneWidget);
  });

  testWidgets('voice message renders duration and toggles playback', (
    tester,
  ) async {
    final player = _FakeVoiceMessagePlayer();
    addTearDown(player.dispose);
    final message = _voiceMessage(
      url: 'https://files.example.test/a.amr',
      msgId: 103,
      lengthSeconds: 18,
      audioText: '识别后的文字',
      showText: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: MessageBubble(
              message: message,
              currentUserId: 7,
              voicePlayer: player,
            ),
          ),
        ),
      ),
    );

    expect(find.text('18"'), findsOneWidget);
    expect(find.text('识别后的文字'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();

    expect(player.playedUrls, ['https://files.example.test/a.amr']);
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
  });

  testWidgets('short text message bubble shrinks to its content', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 520,
            child: MessageBubble(
              message: _textMessage(
                fromId: 3,
                msgId: 104,
                content: '好',
                createdAt: DateTime(2026, 6, 6, 9, 35),
              ),
              currentUserId: 7,
            ),
          ),
        ),
      ),
    );

    final bubble = find.descendant(
      of: find.byType(MessageBubble),
      matching: find.byType(AnimatedContainer),
    );

    expect(bubble, findsOneWidget);
    expect(tester.getSize(bubble).width, lessThan(180));
  });

  testWidgets('single outgoing message shows read receipt', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 520,
            child: MessageBubble(
              message: _textMessage(
                fromId: 7,
                msgId: 105,
                content: 'hello',
                createdAt: DateTime(2026, 6, 6, 9, 36),
                sessionType: SessionType.single,
                read: true,
              ),
              currentUserId: 7,
              readReceipt: const MessageReadReceipt.single(read: true),
            ),
          ),
        ),
      ),
    );

    expect(find.text('已读'), findsOneWidget);
    expect(find.text('未读'), findsNothing);
  });

  testWidgets('group outgoing message shows read count receipt', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 520,
            child: MessageBubble(
              message: _textMessage(
                fromId: 7,
                msgId: 106,
                content: 'group hello',
                createdAt: DateTime(2026, 6, 6, 9, 37),
              ),
              currentUserId: 7,
              readReceipt: const MessageReadReceipt.group(
                readCount: 3,
                unreadCount: 2,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('已读 3'), findsOneWidget);
    expect(find.text('全员已读'), findsNothing);
  });

  testWidgets('group read receipt opens read and unread member lists', (
    tester,
  ) async {
    const receipt = MessageReadReceipt.group(
      readCount: 1,
      unreadCount: 1,
      readMemberIds: [3],
      unreadMemberIds: [4],
    );
    const contacts = {
      3: ContactProfile(
        userId: 3,
        name: 'Alice',
        avatar: '',
        roles: [],
        schoolName: '',
        className: '一班',
        remarkName: '',
      ),
      4: ContactProfile(
        userId: 4,
        name: 'Bob',
        avatar: '',
        roles: [],
        schoolName: '',
        className: '二班',
        remarkName: '',
      ),
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: MessageBubble(
                message: _textMessage(
                  fromId: 7,
                  msgId: 106,
                  content: 'group hello',
                  createdAt: DateTime(2026, 6, 6, 9, 37),
                ),
                currentUserId: 7,
                readReceipt: receipt,
                onReadReceiptTap: (receipt) => showGroupReadReceiptSheet(
                  context: context,
                  receipt: receipt,
                  contactDirectory: contacts,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('已读 1'));
    await tester.pumpAndSettle();

    expect(find.text('群聊已读状态'), findsOneWidget);
    expect(find.text('已读(1)'), findsOneWidget);
    expect(find.text('未读(1)'), findsOneWidget);
    expect(find.text('Alice'), findsOneWidget);

    await tester.tap(find.text('未读(1)'));
    await tester.pumpAndSettle();

    expect(find.text('Bob'), findsOneWidget);
  });

  testWidgets('image preview toolbar copies image link', (tester) async {
    const imageUrl = 'https://files.example.test/preview.png';
    final copiedTexts = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final data = call.arguments as Map<Object?, Object?>;
            copiedTexts.add(data['text']! as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: MessageBubble(
              message: _imageMessage(url: imageUrl, msgId: 101),
              currentUserId: 7,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(CachedNetworkImage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final dialog = find.byType(Dialog);
    final moreActions = find.descendant(
      of: dialog,
      matching: find.byTooltip('更多操作'),
    );
    final closePreview = find.descendant(
      of: dialog,
      matching: find.byTooltip('关闭'),
    );

    expect(moreActions, findsOneWidget);
    expect(closePreview, findsOneWidget);

    await tester.tap(moreActions);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.byKey(const ValueKey('image-preview-copy-action')),
      findsOneWidget,
    );
    await tester.tap(find.text('复制图片链接').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(copiedTexts, [imageUrl]);

    await tester.pump(const Duration(milliseconds: 1700));
    await tester.tap(closePreview);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('message context menu copies text to clipboard', (tester) async {
    final copiedTexts = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final data = call.arguments as Map<Object?, Object?>;
            copiedTexts.add(data['text']! as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            child: MessageBubble(
              message: _textMessage(
                fromId: 3,
                msgId: 102,
                content: 'copy me',
                createdAt: DateTime(2026, 6, 6, 9, 33),
              ),
              currentUserId: 7,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('copy me'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();

    expect(find.text('复制文本'), findsOneWidget);

    await tester.tap(find.text('复制文本'));
    await tester.pumpAndSettle();

    expect(copiedTexts, ['copy me']);
    expect(find.text('已复制文本'), findsOneWidget);
  });

  testWidgets('message hover actions can reply and copy text', (tester) async {
    final copiedTexts = <String>[];
    final repliedMessages = <ChatMessage>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final data = call.arguments as Map<Object?, Object?>;
            copiedTexts.add(data['text']! as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final message = _textMessage(
      fromId: 3,
      msgId: 103,
      content: 'hover copy',
      createdAt: DateTime(2026, 6, 6, 9, 34),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 520,
            child: MessageBubble(
              message: message,
              currentUserId: 7,
              onReply: repliedMessages.add,
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer();
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.text('hover copy')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('回复'));
    await tester.pump();

    expect(repliedMessages, [message]);

    await tester.tap(find.byTooltip('复制文本'));
    await tester.pumpAndSettle();

    expect(copiedTexts, ['hover copy']);
  });

  testWidgets('chat detail can revoke own message from message menu', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    final message = _textMessage(
      fromId: 7,
      msgId: 116,
      content: 'revoke me',
      createdAt: DateTime(2026, 6, 6, 9, 38),
    );
    controller.messages.add(message);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('revoke me'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('撤回'));
    await tester.pumpAndSettle();

    expect(controller.revokedMessages, [message]);
    expect(find.text('您撤回了一条消息'), findsOneWidget);
    expect(find.text('revoke me'), findsNothing);
    expect(find.text('消息已撤回'), findsOneWidget);
  });

  testWidgets('touch swipe on message starts reply', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.add(
      _textMessage(
        fromId: 3,
        msgId: 115,
        content: 'swipe reply',
        createdAt: DateTime(2026, 6, 6, 9, 37),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('swipe reply')),
    );
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(32, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(64, 0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('回复 Teacher'), findsOneWidget);
    expect(find.widgetWithText(TextField, '输入消息'), findsOneWidget);
  });

  testWidgets('chat detail shows unread separator for opened thread', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.openedUnreadCounts[controller.threads.first.session.storageKey] =
        2;
    controller.messages.addAll([
      _textMessage(
        fromId: 3,
        msgId: 201,
        content: 'old read',
        createdAt: DateTime(2026, 6, 6, 9, 1),
      ),
      _textMessage(
        fromId: 3,
        msgId: 202,
        content: 'first unread',
        createdAt: DateTime(2026, 6, 6, 9, 2),
      ),
      _textMessage(
        fromId: 7,
        msgId: 203,
        content: 'reply unread',
        createdAt: DateTime(2026, 6, 6, 9, 3),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('2 条未读消息'), findsOneWidget);
    expect(find.text('first unread'), findsOneWidget);
  });

  testWidgets('composer escape cancels reply draft', (tester) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.add(
      _textMessage(
        fromId: 3,
        msgId: 116,
        content: 'cancel reply',
        createdAt: DateTime(2026, 6, 6, 9, 38),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('cancel reply'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('回复'));
    await tester.pumpAndSettle();

    expect(find.text('回复 Teacher'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('回复 Teacher'), findsNothing);

    final input = find.widgetWithText(TextField, '输入消息');
    await tester.enterText(input, 'plain body');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(controller.sentTexts, ['plain body']);
    expect(controller.sentQuotes, isEmpty);
  });

  testWidgets('composer groups media actions behind attachment menu', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    final draft = TextEditingController();
    addTearDown(draft.dispose);
    var pickedImages = 0;
    var pickedVideos = 0;
    var pickedNotes = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatComposer(
            controller: controller,
            draftController: draft,
            replyTo: null,
            currentUserId: controller.currentUserId,
            contactDirectory: const {},
            onCancelReply: () {},
            onPickImage: () => pickedImages += 1,
            onPickVideo: () => pickedVideos += 1,
            onPickNote: () => pickedNotes += 1,
            onSend: () async {},
          ),
        ),
      ),
    );

    expect(find.byTooltip('添加附件'), findsOneWidget);
    expect(find.byTooltip('发送图片'), findsNothing);
    expect(find.byTooltip('发送视频'), findsNothing);
    expect(find.text('图片'), findsNothing);
    expect(find.text('视频'), findsNothing);

    await tester.tap(find.byTooltip('添加附件'));
    await tester.pumpAndSettle();

    expect(find.text('图片'), findsOneWidget);
    expect(find.text('视频'), findsOneWidget);
    expect(find.text('笔记'), findsOneWidget);

    await tester.tap(find.text('图片'));
    await tester.pumpAndSettle();

    expect(pickedImages, 1);
    expect(pickedVideos, 0);

    await tester.tap(find.byTooltip('添加附件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('视频'));
    await tester.pumpAndSettle();

    expect(pickedImages, 1);
    expect(pickedVideos, 1);
    expect(pickedNotes, 0);

    await tester.tap(find.byTooltip('添加附件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('笔记'));
    await tester.pumpAndSettle();

    expect(pickedImages, 1);
    expect(pickedVideos, 1);
    expect(pickedNotes, 1);
  });

  testWidgets('chat detail sends selected images one by one', (tester) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;

    FilePicker? previousPicker;
    try {
      previousPicker = FilePicker.platform;
    } catch (_) {
      previousPicker = null;
    }

    final imageBytes = Uint8List.fromList([1, 2, 3, 4]);
    final picker = _FakeFilePicker(
      FilePickerResult([
        PlatformFile(
          name: 'first.png',
          size: imageBytes.length,
          bytes: imageBytes,
        ),
        PlatformFile(
          name: 'second.png',
          size: imageBytes.length,
          bytes: imageBytes,
        ),
      ]),
    );
    FilePicker.platform = picker;
    addTearDown(() {
      final picker = previousPicker;
      if (picker != null) FilePicker.platform = picker;
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('添加附件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('图片'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (var attempt = 0; attempt < 100; attempt += 1) {
        if (controller.sentImages.length >= 2) return;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    expect(picker.type, FileType.image);
    expect(picker.allowMultiple, isTrue);
    expect(picker.withData, isTrue);
    expect(controller.sentImages.map((item) => item.fileName), [
      'first.png',
      'second.png',
    ]);
    expect(controller.sentImages.map((item) => item.bytes), [
      imageBytes,
      imageBytes,
    ]);
  });

  testWidgets('composer shows upload progress percentage', (tester) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    final conversation = controller.conversation as ConversationControllerImpl;
    conversation.uploadStatus = LoadStatus.loading;
    conversation.uploadProgress = const UploadProgress(
      sentBytes: 42,
      totalBytes: 100,
      label: '正在上传图片',
    );
    final draft = TextEditingController();
    addTearDown(draft.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatComposer(
            controller: controller,
            draftController: draft,
            replyTo: null,
            currentUserId: controller.currentUserId,
            contactDirectory: const {},
            onCancelReply: () {},
            onPickImage: () {},
            onPickVideo: () {},
            onPickNote: () {},
            onSend: () async {},
          ),
        ),
      ),
    );

    expect(find.text('正在上传图片 42%'), findsOneWidget);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(progress.value, closeTo(0.42, 0.001));
  });

  testWidgets('message menu can start reply and send quote payload', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.add(
      _textMessage(
        fromId: 3,
        msgId: 120,
        content: 'original message',
        createdAt: DateTime(2026, 6, 6, 9, 40),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(
      find.text('original message'),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('回复'));
    await tester.pumpAndSettle();

    expect(find.text('回复 Teacher'), findsOneWidget);

    final input = find.widgetWithText(TextField, '输入消息');
    await tester.enterText(input, 'reply body');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(controller.sentTexts, ['reply body']);
    expect(controller.sentQuotes.single, isNotEmpty);

    final quote =
        jsonDecode(controller.sentQuotes.single) as Map<String, Object?>;
    expect(quote['msgId'], 120);
    expect(quote['type'], 'GROUP_TEXT');
    expect(quote['fromId'], '3');
    expect(quote['content'], 'original message');
    expect(find.text('回复 Teacher'), findsNothing);
  });

  testWidgets('message menu can forward message to selected thread', (
    tester,
  ) async {
    final controller = _controllerWithThreads(
      threads: const [
        ChatThread(
          session: SessionRef(id: 42, type: SessionType.group),
          title: 'Math Group',
          subtitle: 'CLASS',
          avatarUrl: '',
          membersCount: 12,
        ),
        ChatThread(
          session: SessionRef(id: 3, type: SessionType.single),
          title: 'Teacher Chat',
          subtitle: 'School',
          avatarUrl: '',
          membersCount: 1,
        ),
      ],
    );
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    final message = _textMessage(
      fromId: 3,
      msgId: 121,
      content: 'forward this',
      createdAt: DateTime(2026, 6, 6, 9, 41),
    );
    controller.messages.add(message);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('forward this'), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();

    await tester.tap(find.text('转发'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Teacher Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('发送'));
    await tester.pumpAndSettle();

    expect(controller.forwardedMessageBatches, [
      [message],
    ]);
    expect(controller.forwardedTargetBatches.single.single.session.id, 3);
    expect(find.text('消息已转发'), findsOneWidget);
  });

  testWidgets('tapping quote preview scrolls to original message', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final original = _textMessage(
      fromId: 3,
      msgId: 130,
      content: 'quoted origin',
      createdAt: DateTime(2026, 6, 6, 9, 0),
    );
    final reply = _textMessage(
      fromId: 7,
      msgId: 180,
      content: 'reply with quote',
      createdAt: DateTime(2026, 6, 6, 9, 50),
      quote: ChatMessageQuote.fromMessage(original).encode(),
    );
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.addAll([
      original,
      ...List.generate(
        28,
        (index) => _textMessage(
          fromId: index.isEven ? 3 : 7,
          msgId: 131 + index,
          content: 'filler ${index + 1}',
          createdAt: DateTime(2026, 6, 6, 9, index + 1),
        ),
      ),
      reply,
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: _TestConversationScope(
          controller: controller,
          child: const ChatDetail(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('reply with quote'), findsOneWidget);
    expect(find.text('quoted origin'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('quote-preview-130')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump();

    expect(find.text('quoted origin'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 130 &&
            widget.highlighted,
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1900));

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 130 &&
            !widget.highlighted,
      ),
      findsOneWidget,
    );
  });

  testWidgets('tapping missing quote preview shows unavailable feedback', (
    tester,
  ) async {
    final missingQuote = const ChatMessageQuote(
      msgId: 9999,
      type: 'GROUP_TEXT',
      fromId: '3',
      content: 'missing original',
    );
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.add(
      _textMessage(
        fromId: 7,
        msgId: 181,
        content: 'reply to missing',
        createdAt: DateTime(2026, 6, 6, 9, 51),
        quote: missingQuote.encode(),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('quote-preview-9999')));
    await tester.pump();

    expect(find.text('原消息不在当前聊天记录中'), findsOneWidget);
  });

  testWidgets('chat search finds and jumps between message results', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.addAll([
      _textMessage(
        fromId: 3,
        msgId: 190,
        content: 'first needle',
        createdAt: DateTime(2026, 6, 6, 10, 0),
      ),
      _textMessage(
        fromId: 7,
        msgId: 191,
        content: 'plain middle',
        createdAt: DateTime(2026, 6, 6, 10, 1),
      ),
      _textMessage(
        fromId: 3,
        msgId: 192,
        content: 'second needle',
        createdAt: DateTime(2026, 6, 6, 10, 2),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('搜索聊天记录'));
    await tester.pump();

    final searchInput = find.widgetWithText(TextField, '搜索当前聊天');
    expect(searchInput, findsOneWidget);

    await tester.enterText(searchInput, 'needle');
    await tester.pump();

    expect(find.text('1/2'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 190 &&
            widget.highlighted,
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('下一个'));
    await tester.pump();

    expect(find.text('2/2'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 192 &&
            widget.highlighted,
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1900));

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 192 &&
            widget.highlighted,
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('关闭搜索'));
    await tester.pump();

    expect(find.widgetWithText(TextField, '搜索当前聊天'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 192 &&
            widget.highlighted,
      ),
      findsNothing,
    );
  });

  testWidgets('chat search opens from keyboard shortcut', (tester) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;

    await tester.pumpWidget(
      MaterialApp(
        home: _TestConversationScope(
          controller: controller,
          child: const ChatDetail(),
        ),
      ),
    );
    await tester.pump();

    expect(find.widgetWithText(TextField, '搜索当前聊天'), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(find.widgetWithText(TextField, '搜索当前聊天'), findsOneWidget);
  });

  testWidgets('message type browser reuses chat detail message list', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.addAll([
      _textMessage(
        fromId: 3,
        msgId: 200,
        content: 'hello text',
        createdAt: DateTime(2026, 6, 6, 10, 0),
      ),
      _imageMessage(url: 'https://files.example.test/type.png', msgId: 201),
      _textMessage(
        fromId: 7,
        msgId: 202,
        content: 'later text',
        createdAt: DateTime(2026, 6, 6, 10, 2),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('hello text'), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsOneWidget);

    await tester.tap(find.text('Math Group').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('消息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('图片消息'));
    await tester.pump();
    await tester.tap(
      find.ancestor(of: find.text('图片消息'), matching: find.byType(InkWell)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is MessageBubble && widget.message.msgId == 201,
      ),
      findsOneWidget,
    );
    expect(find.text('hello text'), findsNothing);
    expect(find.text('later text'), findsNothing);
    expect(find.widgetWithText(TextField, '输入消息'), findsNothing);
    expect(find.text('更早'), findsNothing);

    await tester.tap(find.byTooltip('退出类型浏览'));
    await tester.pump();

    expect(find.text('hello text'), findsOneWidget);
    expect(find.text('later text'), findsOneWidget);
    expect(find.widgetWithText(TextField, '输入消息'), findsOneWidget);
  });

  testWidgets('message type browser auto loads older matching messages', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.addAll([
      _textMessage(
        fromId: 3,
        msgId: 300,
        content: 'latest text only',
        createdAt: DateTime(2026, 6, 6, 10, 0),
      ),
      _textMessage(
        fromId: 7,
        msgId: 301,
        content: 'another latest text',
        createdAt: DateTime(2026, 6, 6, 10, 1),
      ),
    ]);
    controller.olderMessageBatches.addAll([
      [
        _textMessage(
          fromId: 3,
          msgId: 290,
          content: 'older text page',
          createdAt: DateTime(2026, 6, 5, 10, 0),
        ),
      ],
      [
        _imageMessage(
          url: 'https://files.example.test/auto-type.png',
          msgId: 280,
          createdAt: DateTime(2026, 6, 4, 10, 0),
        ),
      ],
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Math Group').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('消息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('图片消息'));
    await tester.pump();
    await tester.tap(
      find.ancestor(of: find.text('图片消息'), matching: find.byType(InkWell)),
    );
    for (var i = 0; i < 8; i += 1) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(find.text('继续加载'), findsNothing);
    expect(controller.loadOlderCounts, [
      XYConstants.maxChatHistoryPageSize,
      XYConstants.maxChatHistoryPageSize,
      XYConstants.maxChatHistoryPageSize,
    ]);
    expect(find.text('latest text only'), findsNothing);
    expect(find.text('older text page'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is MessageBubble && widget.message.msgId == 280,
      ),
      findsOneWidget,
    );
  });

  testWidgets('message type browser date jump keeps current type filter', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.addAll([
      _textMessage(
        fromId: 3,
        msgId: 210,
        content: 'text on selected day',
        createdAt: DateTime(2026, 6, 5, 9, 0),
      ),
      _imageMessage(
        url: 'https://files.example.test/type-date-older.png',
        msgId: 211,
        createdAt: DateTime(2026, 6, 5, 10, 0),
      ),
      _imageMessage(
        url: 'https://files.example.test/type-date-newer.png',
        msgId: 212,
        createdAt: DateTime(2026, 6, 6, 10, 0),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Math Group').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('消息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('图片消息'));
    await tester.pump();
    await tester.tap(
      find.ancestor(of: find.text('图片消息'), matching: find.byType(InkWell)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('日期'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('5').last);
    await tester.tap(find.text('确定'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('图片消息'), findsOneWidget);
    expect(find.widgetWithText(TextField, '输入消息'), findsNothing);
    expect(find.text('text on selected day'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 211 &&
            widget.highlighted,
      ),
      findsOneWidget,
    );
  });

  testWidgets('message type browser date jump loads older matching type', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.add(
      _imageMessage(
        url: 'https://files.example.test/type-date-newer.png',
        msgId: 220,
        createdAt: DateTime(2026, 6, 6, 10, 0),
      ),
    );
    controller.olderMessageBatches.add([
      _textMessage(
        fromId: 3,
        msgId: 221,
        content: 'older text on selected day',
        createdAt: DateTime(2026, 6, 5, 9, 0),
      ),
      _imageMessage(
        url: 'https://files.example.test/type-date-loaded.png',
        msgId: 222,
        createdAt: DateTime(2026, 6, 5, 10, 0),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Math Group').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('消息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('图片消息'));
    await tester.pump();
    await tester.tap(
      find.ancestor(of: find.text('图片消息'), matching: find.byType(InkWell)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('日期'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('5').last);
    await tester.tap(find.text('确定'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(controller.loadOlderCalls, 2);
    expect(controller.loadOlderCounts, [
      XYConstants.maxChatHistoryPageSize,
      XYConstants.maxChatHistoryPageSize,
    ]);
    expect(find.widgetWithText(TextField, '输入消息'), findsNothing);
    expect(find.text('older text on selected day'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 222 &&
            widget.highlighted,
      ),
      findsOneWidget,
    );
  });

  testWidgets('message type browser date jump falls back to nearest image', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    final nearestImage = _imageMessage(
      url: 'https://files.example.test/type-date-nearest.png',
      msgId: 223,
      createdAt: DateTime(2026, 6, 7, 10, 0),
    );
    controller.messages.addAll([
      _textMessage(
        fromId: 3,
        msgId: 224,
        content: 'text on selected day',
        createdAt: DateTime(2026, 6, 5, 9, 0),
      ),
      nearestImage,
    ]);
    controller.nearestCachedMessage = nearestImage;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedBuilder(
            animation: controller,
            builder: (context, _) => _TestConversationScope(
              controller: controller,
              child: const ChatDetail(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Math Group').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('消息'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('图片消息'));
    await tester.pump();
    await tester.tap(
      find.ancestor(of: find.text('图片消息'), matching: find.byType(InkWell)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('日期'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('5').last);
    await tester.tap(find.text('确定'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('这一天没有图片'), findsNothing);
    expect(find.text('2026-06-05 没有图片消息，已定位到 2026-06-07 附近消息'), findsOneWidget);
    expect(find.text('text on selected day'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is MessageBubble &&
            widget.message.msgId == 223 &&
            widget.highlighted,
      ),
      findsOneWidget,
    );
  });

  testWidgets('group chat resolves sender names from contact directory', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.add(
      _textMessage(
        fromId: 3,
        msgId: 100,
        content: 'hello',
        createdAt: DateTime(2026, 6, 6, 9, 31),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Teacher'), findsOneWidget);
    expect(find.text('hello'), findsOneWidget);
    expect(find.textContaining('3 ·'), findsNothing);
  });

  testWidgets('group chat clusters consecutive messages from same sender', (
    tester,
  ) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.addAll([
      _textMessage(
        fromId: 3,
        msgId: 100,
        content: 'first',
        createdAt: DateTime(2026, 6, 6, 9, 31),
      ),
      _textMessage(
        fromId: 3,
        msgId: 101,
        content: 'second',
        createdAt: DateTime(2026, 6, 6, 9, 32),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Teacher'), findsOneWidget);
    expect(find.text('first'), findsOneWidget);
    expect(find.text('second'), findsOneWidget);
  });

  testWidgets('chat shows pending new message count while scrolled away', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;
    controller.messages.addAll(
      List.generate(
        34,
        (index) => _textMessage(
          fromId: index.isEven ? 3 : 7,
          msgId: index + 1,
          content: 'message ${index + 1}',
          createdAt: DateTime(2026, 6, 6, 9, index),
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => _TestConversationScope(
            controller: controller,
            child: const ChatDetail(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.drag(
      find.byType(ScrollablePositionedList),
      const Offset(0, 420),
    );
    await tester.pump();

    controller.messages.add(
      _textMessage(
        fromId: 3,
        msgId: 35,
        content: 'new while reading',
        createdAt: DateTime(2026, 6, 6, 9, 35),
      ),
    );
    controller.notifyListeners();
    await tester.pump();
    await tester.pump();

    expect(find.text('1 条新消息'), findsOneWidget);

    await tester.tap(find.text('1 条新消息'));
    await tester.pump();

    expect(find.text('1 条新消息'), findsNothing);
  });

  testWidgets('composer sends with Enter and keeps focus', (tester) async {
    final controller = _controllerWithThreads();
    addTearDown(controller.dispose);
    controller.selectedThread = controller.threads.first;

    await tester.pumpWidget(
      MaterialApp(
        home: _TestConversationScope(
          controller: controller,
          child: const ChatDetail(),
        ),
      ),
    );
    await tester.pump();

    final input = find.widgetWithText(TextField, '输入消息');
    await tester.tap(input);
    await tester.enterText(input, 'quick send');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    final editableText = tester.widget<EditableText>(find.byType(EditableText));
    expect(controller.sentTexts, ['quick send']);
    expect(editableText.controller.text, '');
    expect(editableText.focusNode.hasFocus, isTrue);
  });
}

Finder _noteStrokePaints() {
  return find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is NoteStrokePainter,
  );
}

ChatMessage _textMessage({
  required int fromId,
  required int msgId,
  required String content,
  required DateTime createdAt,
  SessionType sessionType = SessionType.group,
  bool read = true,
  String quote = '',
  String status = 'OK',
  String statusOperator = '',
}) {
  final kind = sessionType == SessionType.group
      ? MessageKind.groupText
      : MessageKind.singleText;
  return ChatMessage(
    fromId: fromId,
    sessionId: 42,
    toId: 42,
    sessionType: sessionType,
    token: 'text-token-$msgId',
    msgId: msgId,
    kind: kind,
    typeName: kind.wireName,
    content: content,
    createdTime: createdAt.millisecondsSinceEpoch,
    status: status,
    statusOperator: statusOperator,
    extend: '',
    sendTime: 0,
    flag: 0,
    read: read,
    quote: quote,
  );
}

ChatMessage _imageMessage({
  required String url,
  required int msgId,
  int width = 320,
  int height = 240,
  DateTime? createdAt,
}) {
  return ChatMessage(
    fromId: 7,
    sessionId: 42,
    toId: 42,
    sessionType: SessionType.group,
    token: 'image-token-$msgId',
    msgId: msgId,
    kind: MessageKind.groupImage,
    typeName: MessageKind.groupImage.wireName,
    content: jsonEncode({
      'serverimg_url': url,
      'img_width': width,
      'img_height': height,
    }),
    createdTime:
        (createdAt ?? DateTime(2026, 6, 6, 9, 30)).millisecondsSinceEpoch,
    status: 'OK',
    extend: '',
    sendTime: 0,
    flag: 0,
    read: true,
  );
}

ChatMessage _noteMessage({
  required String url,
  required int msgId,
  required String strokesJson,
  int width = 240,
  int height = 320,
}) {
  return ChatMessage(
    fromId: 7,
    sessionId: 42,
    toId: 42,
    sessionType: SessionType.group,
    token: 'note-token-$msgId',
    msgId: msgId,
    kind: MessageKind.groupNote,
    typeName: MessageKind.groupNote.wireName,
    content: jsonEncode({
      'serverimg_url': url,
      'img_width': width,
      'img_height': height,
      'noteId': msgId,
      'shared': true,
      'strokes': strokesJson,
      'strokesUrl': 'https://files.example.test/note_$msgId.txt',
    }),
    createdTime: DateTime(2026, 6, 6, 9, 30).millisecondsSinceEpoch,
    status: 'OK',
    extend: '',
    sendTime: 0,
    flag: 0,
    read: true,
  );
}

ChatMessage _voiceMessage({
  required String url,
  required int msgId,
  required int lengthSeconds,
  String audioText = '',
  bool showText = false,
}) {
  return ChatMessage(
    fromId: 7,
    sessionId: 42,
    toId: 42,
    sessionType: SessionType.group,
    token: 'voice-token-$msgId',
    msgId: msgId,
    kind: MessageKind.groupAudio,
    typeName: MessageKind.groupAudio.wireName,
    content: jsonEncode({
      'serverpath': url,
      'localpath': '',
      'voicelength': lengthSeconds,
      'hasread': 0,
      'audioText': audioText,
      'showText': showText,
    }),
    createdTime: DateTime(2026, 6, 6, 9, 31).millisecondsSinceEpoch,
    status: 'OK',
    extend: '',
    sendTime: 0,
    flag: 0,
    read: true,
  );
}

_WidgetTestAppController _controllerWithThreads({
  ChatMessage? latestMessage,
  List<ChatThread>? threads,
}) {
  final controller = _WidgetTestAppController();
  controller.auth.authStatus = AuthStatus.signedIn;
  controller.bootstrap.bootstrapStatus = LoadStatus.idle;
  controller.bootstrap.bootstrapData = BootstrapData(
    currentUser: const UserInfo(
      userId: 7,
      schoolId: 10,
      schoolName: 'School',
      roles: ['teacher'],
      name: 'Self',
      sex: 1,
    ),
    contacts: const ContactsResponse(
      selfUsers: [],
      categories: [],
      relationships: [],
      users: [],
    ),
    groups: const GroupsResponse(groups: []),
    contactDirectory: const {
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
    },
    threads:
        threads ??
        [
          ChatThread(
            session: const SessionRef(id: 42, type: SessionType.group),
            title: 'Math Group',
            subtitle: 'CLASS',
            avatarUrl: '',
            membersCount: 12,
            latestMessage: latestMessage,
          ),
        ],
  );
  return controller;
}

class _TestConversationScope extends StatelessWidget {
  const _TestConversationScope({required this.controller, required this.child});

  final AppController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        appControllerProvider.overrideWith(
          (ref) => controller,
          disposeNotifier: false,
        ),
        conversationControllerProvider.overrideWithValue(controller),
      ],
      child: child,
    );
  }
}

class _WidgetTestAppController extends AppController {
  final List<String> sentTexts = [];
  final List<String> sentQuotes = [];
  final List<_SentImage> sentImages = [];
  final List<ChatMessage> revokedMessages = [];
  final List<List<ChatMessage>> forwardedMessageBatches = [];
  final List<List<ChatThread>> forwardedTargetBatches = [];
  final List<List<ChatMessage>> olderMessageBatches = [];
  final Map<String, int> openedUnreadCounts = {};
  ChatMessage? nearestCachedMessage;
  int loadOlderCalls = 0;
  final List<int> loadOlderCounts = [];
  int _messagesVersionOverride = 0;

  @override
  int get currentUserId => 7;

  @override
  int get messagesVersion => _messagesVersionOverride;

  @override
  int openedUnreadCountFor(SessionRef session) {
    return openedUnreadCounts[session.storageKey] ?? 0;
  }

  @override
  Future<void> selectThread(ChatThread thread) async {
    selectedThread = thread;
    if (thread.unreadCount > 0) {
      openedUnreadCounts[thread.session.storageKey] = thread.unreadCount;
    }
    messages.clear();
    _markMessagesChanged();
    notifyListeners();
  }

  @override
  Future<bool> sendTextMessage(String content, {String? quote}) async {
    sentTexts.add(content.trim());
    if (quote != null) sentQuotes.add(quote);
    return true;
  }

  @override
  Future<bool> sendImageMessage({
    required String fileName,
    required List<int> bytes,
    required int width,
    required int height,
  }) async {
    sentImages.add(
      _SentImage(
        fileName: fileName,
        bytes: Uint8List.fromList(bytes),
        width: width,
        height: height,
      ),
    );
    return true;
  }

  @override
  Future<bool> revokeMessage(ChatMessage message) async {
    revokedMessages.add(message);
    final index = messages.indexWhere(
      (item) => _testMessageKey(item) == _testMessageKey(message),
    );
    if (index < 0) return false;
    messages[index] = message.revokedBy(
      currentUserId,
      now: DateTime.fromMillisecondsSinceEpoch(1777868613656),
    );
    _markMessagesChanged();
    notifyListeners();
    return true;
  }

  @override
  Future<bool> forwardMessages(
    List<ChatMessage> sourceMessages,
    List<ChatThread> targetThreads,
  ) async {
    forwardedMessageBatches.add(sourceMessages.toList(growable: false));
    forwardedTargetBatches.add(targetThreads.toList(growable: false));
    return true;
  }

  @override
  Future<OlderMessagesLoadResult> loadOlderMessages({
    bool quiet = false,
    int count = 50,
  }) async {
    loadOlderCalls += 1;
    loadOlderCounts.add(count);
    if (olderMessageBatches.isEmpty) {
      return const OlderMessagesLoadResult(
        changed: false,
        reachedHistoryStart: true,
      );
    }
    messages.insertAll(0, olderMessageBatches.removeAt(0));
    _markMessagesChanged();
    if (!quiet) notifyListeners();
    return const OlderMessagesLoadResult(
      changed: true,
      reachedHistoryStart: false,
    );
  }

  @override
  Future<ChatMessage?> findNearestCachedMessageToDate({
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) async {
    final message = nearestCachedMessage;
    if (message == null) return null;
    if (payloadTypes != null && !payloadTypes.contains(message.payload.type)) {
      return null;
    }
    if (!messages.any((item) => item.msgId == message.msgId)) {
      messages.add(message);
      messages.sort((a, b) => a.createdTime.compareTo(b.createdTime));
      _markMessagesChanged();
      notifyListeners();
    }
    return message;
  }

  void _markMessagesChanged() {
    _messagesVersionOverride += 1;
  }

  String _testMessageKey(ChatMessage message) {
    if (message.msgId > 0) return 'msg:${message.msgId}';
    if (message.token.isNotEmpty) return 'token:${message.token}';
    return 'local:${message.sessionId}:${message.createdTime}:${message.fromId}';
  }
}

class _SentImage {
  const _SentImage({
    required this.fileName,
    required this.bytes,
    required this.width,
    required this.height,
  });

  final String fileName;
  final Uint8List bytes;
  final int width;
  final int height;
}

class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.result);

  final FilePickerResult? result;
  FileType? type;
  bool? allowMultiple;
  bool? withData;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    @Deprecated(
      'allowCompression is deprecated and has no effect. Use compressionQuality instead.',
    )
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    this.type = type;
    this.allowMultiple = allowMultiple;
    this.withData = withData;
    return result;
  }
}

class _FakeVoiceMessagePlayer extends VoiceMessagePlayer {
  final playedUrls = <String>[];

  String? _activeId;
  VoicePlaybackStatus _status = VoicePlaybackStatus.idle;

  @override
  String? get activeId => _activeId;

  @override
  VoicePlaybackStatus get status => _status;

  @override
  Duration get position => Duration.zero;

  @override
  Duration get duration => const Duration(seconds: 18);

  @override
  String get errorMessage => '';

  @override
  Future<void> toggle({required String id, required String url}) async {
    playedUrls.add(url);
    _activeId = id;
    _status = VoicePlaybackStatus.playing;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    _activeId = null;
    _status = VoicePlaybackStatus.idle;
    notifyListeners();
  }
}
