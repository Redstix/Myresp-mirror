import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/xy_api_client.dart';
import 'package:my_resp/state/chat_session_scope.dart';

/// 验证会话作用域的防陈旧守卫内核：版本自增、选择比对、仓库绑定与清空。
void main() {
  const thread = ChatThread(
    session: SessionRef(id: 42, type: SessionType.group),
    title: 'Group',
    subtitle: '',
    avatarUrl: '',
    membersCount: 2,
  );

  ChatRepository repositoryForUser(int userId) {
    final client = MockClient((request) async {
      fail('unexpected HTTP call to ${request.url}');
    });
    return ChatRepository(
      XYApiClient(
        session: AuthSession(jwt: 'jwt', userId: userId, claims: const {}),
        httpClient: client,
      ),
    );
  }

  test('beginSelection bumps version and records the selection', () {
    final scope = ChatSessionScope();

    final v1 = scope.beginSelection(thread);
    final v2 = scope.beginSelection(thread);

    expect(v1, 1);
    expect(v2, 2);
    expect(scope.selectedThread, thread);
    expect(scope.selectionVersion, 2);
  });

  test('isCurrentSelection requires repository, version and session', () {
    final scope = ChatSessionScope()..bindRepository(repositoryForUser(7));
    final version = scope.beginSelection(thread);

    expect(scope.isCurrentSelection(thread.session, version), isTrue);
    // 版本落后 → 陈旧
    expect(scope.isCurrentSelection(thread.session, version - 1), isFalse);
    // 会话不符 → 陈旧
    expect(
      scope.isCurrentSelection(
        const SessionRef(id: 9, type: SessionType.single),
        version,
      ),
      isFalse,
    );
  });

  test('isCurrentSelection is false without a repository', () {
    final scope = ChatSessionScope();
    final version = scope.beginSelection(thread);

    expect(scope.isCurrentSelection(thread.session, version), isFalse);
  });

  test('bindRepository bumps version and exposes the user id', () {
    final scope = ChatSessionScope();
    expect(scope.currentUserId, 0);

    scope.bindRepository(repositoryForUser(7));

    expect(scope.selectionVersion, 1);
    expect(scope.currentUserId, 7);
  });

  test('clearSelection drops the selected thread', () {
    final scope = ChatSessionScope()..beginSelection(thread);

    scope.clearSelection();

    expect(scope.selectedThread, isNull);
  });
}
