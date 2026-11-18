import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/state/conversation_controller.dart';
import 'package:my_resp/state/conversation_controller_impl.dart';
import 'package:my_resp/state/conversation_host.dart';

/// 用假宿主隔离验证 ConversationControllerImpl 与 ConversationHost 的契约：
/// 共享上下文读取走宿主、线程改写回交宿主、会话本地状态自洽。
void main() {
  final thread = ChatThread(
    session: const SessionRef(id: 42, type: SessionType.group),
    title: 'Math Group',
    subtitle: 'CLASS',
    avatarUrl: '',
    membersCount: 12,
  );

  test('selection context getters delegate to the host', () {
    final host = _FakeHost()
      ..currentUserId = 9
      ..selectedThread = thread
      ..threads = [thread];
    final controller = ConversationControllerImpl(host: host);
    addTearDown(controller.dispose);

    expect(controller.currentUserId, 9);
    expect(controller.selectedThread, thread);
    expect(controller.threads, [thread]);
  });

  test('onThreadSelected records opened unread and marks thread read', () {
    final host = _FakeHost()..selectedThread = thread;
    final controller = ConversationControllerImpl(host: host);
    addTearDown(controller.dispose);

    controller.onThreadSelected(thread.copyWith(unreadCount: 3));

    expect(controller.openedUnreadCountFor(thread.session), 3);
    // markThreadReadLocally 通过宿主把未读清零。
    expect(host.threadUpdates.single.session, thread.session);
    expect(host.threadUpdates.single.resort, isFalse);
  });

  test('reset clears messages and status', () {
    final host = _FakeHost()..selectedThread = thread;
    final controller = ConversationControllerImpl(host: host);
    addTearDown(controller.dispose);

    controller.reset();

    expect(controller.messages, isEmpty);
    expect(controller.conversationStatus.messagesStatus, LoadStatus.idle);
    expect(controller.conversationStatus.sendStatus, LoadStatus.idle);
  });

  test('sendTextMessage is a no-op without a repository', () async {
    final host = _FakeHost()..selectedThread = thread;
    final controller = ConversationControllerImpl(host: host);
    addTearDown(controller.dispose);

    final ok = await controller.sendTextMessage('hello');

    expect(ok, isFalse);
    expect(controller.conversationStatus.sendStatus, LoadStatus.idle);
  });
}

class _FakeHost implements ConversationHost {
  @override
  ChatRepository? repository;
  @override
  ChatThread? selectedThread;
  @override
  int selectionVersion = 0;
  @override
  int currentUserId = 7;
  @override
  bool hasBootstrap = true;
  @override
  List<ChatThread> threads = const [];
  @override
  Map<int, ContactProfile> contactDirectory = const {};

  final List<({SessionRef session, bool resort})> threadUpdates = [];

  @override
  bool isCurrentSelection(SessionRef session, int version) =>
      selectionVersion == version && selectedThread?.session == session;

  @override
  GroupInfo? groupFor(SessionRef session) => null;

  @override
  void updateThread(
    SessionRef session,
    ChatThread Function(ChatThread thread) update, {
    required bool resort,
  }) {
    threadUpdates.add((session: session, resort: resort));
  }

  @override
  void restoreThreadState(List<ChatThread> threads, ChatThread? selected) {}

  @override
  void mergeContactProfiles(List<ContactProfile> profiles) {}
}
