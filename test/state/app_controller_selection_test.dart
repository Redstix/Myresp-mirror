import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/bootstrap_data.dart';
import 'package:my_resp/data/chat_history_page.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/realtime/realtime_client.dart';
import 'package:my_resp/data/realtime/realtime_message.dart';
import 'package:my_resp/data/session_store.dart';
import 'package:my_resp/data/xy_api_client.dart';
import 'package:my_resp/state/app_controller.dart';

void main() {
  test('stale chat loads cannot merge messages into current thread', () async {
    final repository = _SelectionTestRepository();
    final controller = AppController(
      sessionStore: _MemorySessionStore(),
      realtimeFactory: (_) => _NoopRealtimeConnection(),
      repositoryFactory: (_) => repository,
    );
    addTearDown(controller.dispose);

    await controller.auth.signIn(_jwt({'uid': '7'}), persist: false);
    repository.controlled = true;

    final firstSelection = controller.selectThread(_threadA);
    await repository.awaitRecentRequest(_threadA.session);

    final secondSelection = controller.selectThread(_threadB);
    await repository.awaitRecentRequest(_threadB.session);

    repository.completeRecent(_threadB.session, [
      _textMessage(
        session: _threadB.session,
        msgId: 201,
        content: 'thread b cached',
      ),
    ]);
    await repository.awaitLatestRequest(_threadB.session);
    repository.completeLatest(_threadB.session, [
      _textMessage(
        session: _threadB.session,
        msgId: 202,
        content: 'thread b network',
      ),
    ]);
    await secondSelection;

    expect(controller.selectedThread?.session, _threadB.session);
    expect(controller.messages.map((message) => message.content), [
      'thread b cached',
      'thread b network',
    ]);

    repository.completeRecent(_threadA.session, [
      _textMessage(
        session: _threadA.session,
        msgId: 101,
        content: 'thread a cached',
      ),
    ]);
    repository.completeLatest(_threadA.session, [
      _textMessage(
        session: _threadA.session,
        msgId: 102,
        content: 'thread a network',
      ),
    ]);
    await firstSelection;

    expect(controller.selectedThread?.session, _threadB.session);
    expect(controller.messages.map((message) => message.content), [
      'thread b cached',
      'thread b network',
    ]);
    expect(
      controller.messages.every(
        (message) => message.session == _threadB.session,
      ),
      isTrue,
    );
  });

  test(
    'sparse cached messages do not move the continuous history cursor',
    () async {
      final repository = _SelectionTestRepository();
      final controller = AppController(
        sessionStore: _MemorySessionStore(),
        realtimeFactory: (_) => _NoopRealtimeConnection(),
        repositoryFactory: (_) => repository,
      );
      addTearDown(controller.dispose);

      await controller.auth.signIn(_jwt({'uid': '7'}), persist: false);
      repository.controlled = true;

      final selection = controller.selectThread(_threadA);
      await repository.awaitRecentRequest(_threadA.session);
      repository.completeRecent(_threadA.session, const []);
      await repository.awaitLatestRequest(_threadA.session);
      repository.completeLatest(_threadA.session, [
        _textMessage(
          session: _threadA.session,
          msgId: 1000,
          content: 'latest page first',
        ),
        _textMessage(
          session: _threadA.session,
          msgId: 1001,
          content: 'latest page last',
        ),
      ]);
      await selection;

      repository.nearestCachedMessage = _textMessage(
        session: _threadA.session,
        msgId: 100,
        content: 'sparse cached old message',
      );
      final cached = await controller.findNearestCachedMessageToDate(
        date: DateTime(2025),
      );
      expect(cached?.msgId, 100);
      expect(controller.messages.first.msgId, 100);

      repository.nextOlderPage = [
        _textMessage(
          session: _threadA.session,
          msgId: 950,
          content: 'older continuous page',
        ),
      ];
      final result = await controller.loadOlderMessages(quiet: true, count: 50);

      expect(result.changed, isTrue);
      expect(repository.olderBeforeMsgIds, [1000]);
      expect(
        controller.messages.map((message) => message.msgId),
        contains(950),
      );
    },
  );
}

const _threadA = ChatThread(
  session: SessionRef(id: 42, type: SessionType.group),
  title: '群聊 A',
  subtitle: 'GROUP',
  avatarUrl: '',
  membersCount: 3,
);

const _threadB = ChatThread(
  session: SessionRef(id: 77, type: SessionType.single),
  title: '用户 B',
  subtitle: 'SINGLE',
  avatarUrl: '',
  membersCount: 2,
);

class _SelectionTestRepository extends ChatRepository {
  _SelectionTestRepository()
    : super(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt', userId: 7, claims: {}),
        ),
      );

  final _recentRequests = <String, Completer<List<ChatMessage>>>{};
  final _latestRequests = <String, Completer<List<ChatMessage>>>{};
  final _recentRequested = <String, Completer<void>>{};
  final _latestRequested = <String, Completer<void>>{};
  final olderBeforeMsgIds = <int>[];
  List<ChatMessage> nextOlderPage = const [];
  ChatMessage? nearestCachedMessage;
  var controlled = false;

  @override
  Future<BootstrapData?> getCachedBootstrap() async => _bootstrapData;

  @override
  Future<BootstrapData> bootstrap({bool preferCache = false}) async {
    return _bootstrapData;
  }

  @override
  Future<List<ChatMessage>> getCachedRecentMessages(
    SessionRef session, {
    int count = 80,
  }) {
    if (!controlled) return Future.value(const []);
    final key = session.storageKey;
    _recentRequested.putIfAbsent(key, Completer<void>.new).complete();
    return _recentRequests
        .putIfAbsent(key, Completer<List<ChatMessage>>.new)
        .future;
  }

  @override
  Future<List<ChatMessage>> getLatestMessages(
    SessionRef session, {
    int count = 50,
  }) {
    if (!controlled) return Future.value(const []);
    final key = session.storageKey;
    _latestRequested.putIfAbsent(key, Completer<void>.new).complete();
    return _latestRequests
        .putIfAbsent(key, Completer<List<ChatMessage>>.new)
        .future;
  }

  @override
  Future<ChatHistoryPage> getOlderMessages(
    SessionRef session, {
    required int beforeMsgId,
    int count = 50,
  }) async {
    olderBeforeMsgIds.add(beforeMsgId);
    return ChatHistoryPage(
      messages: nextOlderPage,
      reachedHistoryStart: nextOlderPage.length < count,
    );
  }

  @override
  Future<ChatMessage?> findNearestCachedMessageToDate(
    SessionRef session, {
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) async {
    return nearestCachedMessage;
  }

  @override
  Future<List<ContactProfile>> getContactProfiles(Iterable<int> userIds) async {
    return const [];
  }

  @override
  Future<void> confirmReadMessages(
    SessionRef session, {
    required int maxMsgId,
  }) async {}

  Future<void> awaitRecentRequest(SessionRef session) {
    return _recentRequested
        .putIfAbsent(session.storageKey, Completer<void>.new)
        .future;
  }

  Future<void> awaitLatestRequest(SessionRef session) {
    return _latestRequested
        .putIfAbsent(session.storageKey, Completer<void>.new)
        .future;
  }

  void completeRecent(SessionRef session, List<ChatMessage> messages) {
    _recentRequests[session.storageKey]?.complete(messages);
  }

  void completeLatest(SessionRef session, List<ChatMessage> messages) {
    _latestRequests[session.storageKey]?.complete(messages);
  }

  @override
  void close() {}
}

class _MemorySessionStore extends SessionStore {
  final _accounts = <int, SavedAccount>{};
  final _selectedKeys = <int, String>{};
  int? _currentUserId;

  @override
  Future<String?> loadJwt() async {
    final currentUserId = _currentUserId;
    if (currentUserId == null) return null;
    return _accounts[currentUserId]?.jwt;
  }

  @override
  Future<List<SavedAccount>> loadAccounts() async {
    return _accounts.values.toList(growable: false);
  }

  @override
  Future<SavedAccount?> loadAccount(int userId) async => _accounts[userId];

  @override
  Future<void> saveJwt(String jwt) async {
    final session = AuthSession.fromJwt(jwt);
    _accounts[session.userId] = SavedAccount(userId: session.userId, jwt: jwt);
    _currentUserId = session.userId;
  }

  @override
  Future<void> setCurrentUserId(int userId) async {
    if (_accounts.containsKey(userId)) {
      _currentUserId = userId;
    }
  }

  @override
  Future<void> updateCurrentAccountProfile({
    String? displayName,
    String? schoolName,
    String? avatarUrl,
  }) async {
    final currentUserId = _currentUserId;
    if (currentUserId == null) return;
    final current = _accounts[currentUserId];
    if (current == null) return;
    _accounts[currentUserId] = current.copyWith(
      displayName: displayName,
      schoolName: schoolName,
      avatarUrl: avatarUrl,
    );
  }

  @override
  Future<void> clearJwt() async {
    final currentUserId = _currentUserId;
    if (currentUserId != null) {
      _accounts.remove(currentUserId);
    }
    _currentUserId = null;
  }

  @override
  Future<String?> loadSelectedSessionKey() async {
    final currentUserId = _currentUserId;
    if (currentUserId == null) return null;
    return _selectedKeys[currentUserId];
  }

  @override
  Future<void> saveSelectedSessionKey(String key) async {
    final currentUserId = _currentUserId;
    if (currentUserId == null) return;
    _selectedKeys[currentUserId] = key;
  }
}

class _NoopRealtimeConnection implements RealtimeConnection {
  final _events = StreamController<RealtimeEvent>.broadcast();

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  void connect() {}

  @override
  Future<void> close() async {
    await _events.close();
  }
}

const _bootstrapData = BootstrapData(
  currentUser: UserInfo(
    userId: 7,
    schoolId: 10,
    schoolName: '学校',
    roles: ['student'],
    name: '我',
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
  threads: [_threadA, _threadB],
);

ChatMessage _textMessage({
  required SessionRef session,
  required int msgId,
  required String content,
}) {
  final kind = session.type == SessionType.group
      ? MessageKind.groupText
      : MessageKind.singleText;
  return ChatMessage(
    fromId: session.type == SessionType.group ? 3 : session.id,
    sessionId: session.id,
    toId: session.id,
    sessionType: session.type,
    token: 'token-$msgId',
    msgId: msgId,
    kind: kind,
    typeName: kind.wireName,
    content: content,
    createdTime: DateTime(2026, 6, 9, 10, msgId % 60).millisecondsSinceEpoch,
    status: 'OK',
    extend: '',
    sendTime: 0,
    flag: 0,
    read: true,
  );
}

String _jwt(Map<String, Object?> payload) {
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encoded.signature';
}
