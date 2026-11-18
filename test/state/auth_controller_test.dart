import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/session_store.dart';
import 'package:my_resp/data/user_token_client.dart';
import 'package:my_resp/state/auth_controller.dart';

/// 隔离验证 AuthController 的认证状态机与会话编排委派：
/// 恢复无凭证 → 登出；JWT 登录 → 走宿主三步并置 signedIn；失败 → 解绑回滚。
void main() {
  UserTokenClient tokenClient() => UserTokenClient(
    httpClient: MockClient((request) async {
      fail('unexpected token fetch to ${request.url}');
    }),
  );

  AuthController build(_MemorySessionStore store, _FakeAuthHost host) {
    final controller = AuthController(
      sessionStore: store,
      userTokenClient: tokenClient(),
      ownsUserTokenClient: true,
      host: host,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  test('restoreSession without a stored jwt ends signed out', () async {
    final controller = build(_MemorySessionStore(), _FakeAuthHost());

    await controller.restoreSession();

    expect(controller.authStatus, AuthStatus.signedOut);
  });

  test('signIn opens the session through the host and signs in', () async {
    final host = _FakeAuthHost();
    final controller = build(_MemorySessionStore(), host);

    await controller.signIn(_jwt({'uid': '7'}), persist: true);

    expect(controller.authStatus, AuthStatus.signedIn);
    expect(host.prepareCalls, 1);
    expect(host.startRealtimeCalls, 1);
    expect(host.loadBootstrapCalls, 1);
  });

  test('signIn with an invalid jwt fails and unbinds the repository', () async {
    final host = _FakeAuthHost();
    final controller = build(_MemorySessionStore(), host);

    await controller.signIn('not-a-jwt');

    expect(controller.authStatus, AuthStatus.failed);
    expect(controller.authError, isNotNull);
    expect(host.unbindCalls, 1);
    expect(host.prepareCalls, 0);
  });

  test('switchAccount to the current user is a no-op success', () async {
    final store = _MemorySessionStore();
    await store.saveJwt(_jwt({'uid': '7'}));
    final host = _FakeAuthHost()..currentUserId = 7;
    final controller = build(store, host);

    final ok = await controller.switchAccount(7);

    expect(ok, isTrue);
    expect(host.prepareCalls, 0);
  });

  test('signOut tears down the session and signs out', () async {
    final host = _FakeAuthHost();
    final controller = build(_MemorySessionStore(), host);

    await controller.signOut();

    expect(controller.authStatus, AuthStatus.signedOut);
    expect(host.tearDownCalls, 1);
  });
}

class _FakeAuthHost implements AuthHost {
  int prepareCalls = 0;
  int startRealtimeCalls = 0;
  int unbindCalls = 0;
  int tearDownCalls = 0;
  int loadBootstrapCalls = 0;
  @override
  int currentUserId = 0;

  @override
  void prepareNewSession(AuthSession session) {
    prepareCalls += 1;
  }

  @override
  void startRealtime(AuthSession session) {
    startRealtimeCalls += 1;
  }

  @override
  void unbindRepository() {
    unbindCalls += 1;
  }

  @override
  void tearDownSession() {
    tearDownCalls += 1;
  }

  @override
  Future<void> loadBootstrap() async {
    loadBootstrapCalls += 1;
  }
}

class _MemorySessionStore extends SessionStore {
  final _accounts = <int, SavedAccount>{};
  int? _currentUserId;

  @override
  Future<String?> loadJwt() async => _currentUserId == null
      ? null
      : _accounts[_currentUserId]?.jwt;

  @override
  Future<List<SavedAccount>> loadAccounts() async =>
      _accounts.values.toList(growable: false);

  @override
  Future<SavedAccount?> loadAccount(int userId) async => _accounts[userId];

  @override
  Future<void> saveJwt(String jwt) async {
    final session = AuthSession.fromJwt(jwt);
    _accounts[session.userId] = SavedAccount(userId: session.userId, jwt: jwt);
    _currentUserId = session.userId;
  }

  @override
  Future<void> clearJwt() async {
    final current = _currentUserId;
    if (current != null) _accounts.remove(current);
    _currentUserId = null;
  }
}

String _jwt(Map<String, Object?> payload) {
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encoded.signature';
}
