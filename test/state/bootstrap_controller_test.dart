import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/bootstrap_data.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/xy_api_client.dart';
import 'package:my_resp/state/bootstrap_controller.dart';
import 'package:my_resp/state/chat_session_scope.dart';
import 'package:my_resp/state/conversation_controller.dart' show LoadStatus;

/// 隔离验证 BootstrapController：缓存优先载入触发宿主回调；线程局部更新会
/// 同步 scope.selectedThread；联系人资料并入目录。
void main() {
  const threadA = ChatThread(
    session: SessionRef(id: 42, type: SessionType.group),
    title: 'A',
    subtitle: 'GROUP',
    avatarUrl: '',
    membersCount: 3,
  );

  const data = BootstrapData(
    currentUser: UserInfo(
      userId: 7,
      schoolId: 10,
      schoolName: 'School',
      roles: ['student'],
      name: 'Self',
      sex: 1,
    ),
    contacts: ContactsResponse(
      selfUsers: [],
      categories: [],
      relationships: [],
      users: [],
    ),
    groups: GroupsResponse(groups: []),
    contactDirectory: {},
    threads: [threadA],
  );

  test('loadBootstrap (cached) applies data and runs host callbacks', () async {
    final scope = ChatSessionScope()..bindRepository(_FakeBootstrapRepository());
    final host = _FakeBootstrapHost();
    final controller = BootstrapController(scope: scope, host: host);
    addTearDown(controller.dispose);

    await controller.loadBootstrap();

    expect(controller.bootstrapData?.threads, [threadA]);
    expect(controller.threads, [threadA]);
    expect(controller.bootstrapStatus, LoadStatus.idle);
    expect(host.senderFailuresCleared, isTrue);
    expect(host.appliedUser?.userId, 7);
    expect(host.restoreCalls, 1);
  });

  test('updateThread mutates the thread and syncs the scope selection', () {
    final scope = ChatSessionScope()..bindRepository(_FakeBootstrapRepository());
    final controller = BootstrapController(scope: scope, host: _FakeBootstrapHost())
      ..bootstrapData = data;
    addTearDown(controller.dispose);
    scope.selectedThread = threadA;

    controller.updateThread(
      threadA.session,
      (thread) => thread.copyWith(unreadCount: 9),
      resort: false,
    );

    expect(controller.threads.single.unreadCount, 9);
    expect(scope.selectedThread?.unreadCount, 9);
  });

  test('mergeContactProfiles folds profiles into the directory', () {
    final controller = BootstrapController(
      scope: ChatSessionScope(),
      host: _FakeBootstrapHost(),
    )..bootstrapData = data;
    addTearDown(controller.dispose);

    controller.mergeContactProfiles(const [
      ContactProfile(
        userId: 3,
        name: 'Teacher',
        avatar: '',
        roles: ['teacher'],
        schoolName: 'School',
        className: 'Class 1',
        remarkName: '',
      ),
    ]);

    expect(controller.contactDirectory[3]?.name, 'Teacher');
  });
}

class _FakeBootstrapRepository extends ChatRepository {
  _FakeBootstrapRepository()
    : super(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt', userId: 7, claims: {}),
          httpClient: MockClient((request) async {
            throw StateError('unexpected HTTP call to ${request.url}');
          }),
        ),
      );

  @override
  Future<BootstrapData?> getCachedBootstrap() async => _BootstrapControllerTestData.data;

  @override
  Future<BootstrapData> bootstrap({bool preferCache = false}) async =>
      _BootstrapControllerTestData.data;

  @override
  void close() {}
}

class _FakeBootstrapHost implements BootstrapHost {
  UserInfo? appliedUser;
  bool senderFailuresCleared = false;
  int restoreCalls = 0;

  @override
  Future<void> onBootstrapApplied(UserInfo? currentUser) async {
    appliedUser = currentUser;
  }

  @override
  Future<void> restoreSelectedThread() async {
    restoreCalls += 1;
  }

  @override
  void clearSenderProfileLookupFailures() {
    senderFailuresCleared = true;
  }
}

class _BootstrapControllerTestData {
  static const data = BootstrapData(
    currentUser: UserInfo(
      userId: 7,
      schoolId: 10,
      schoolName: 'School',
      roles: ['student'],
      name: 'Self',
      sex: 1,
    ),
    contacts: ContactsResponse(
      selfUsers: [],
      categories: [],
      relationships: [],
      users: [],
    ),
    groups: GroupsResponse(groups: []),
    contactDirectory: {},
    threads: [
      ChatThread(
        session: SessionRef(id: 42, type: SessionType.group),
        title: 'A',
        subtitle: 'GROUP',
        avatarUrl: '',
        membersCount: 3,
      ),
    ],
  );
}
