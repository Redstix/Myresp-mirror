import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/xy_api_client.dart';
import 'package:my_resp/state/group_management_controller.dart';

void main() {
  test('addMembers filters self, active members and duplicates', () async {
    late Map<String, Object?> body;
    final host = _FakeGroupManagementHost(
      repository: _repository((request) async {
        body = jsonDecode(request.body) as Map<String, Object?>;
        return http.Response('', 204);
      }),
    );
    final controller = GroupManagementController(host: host);
    addTearDown(controller.dispose);

    final ok = await controller.addMembers(_session, [7, 3, 4, 4, -1]);

    expect(ok, isTrue);
    expect(body['name'], 'Class Group');
    expect(body['joinedMembers'], [4]);
    expect(body['removedMembers'], isEmpty);
    expect(host.appliedJoined, {4});
    expect(controller.message, '群成员已添加');
  });

  test('owner dissolves with sync and removes local session', () async {
    late http.Request captured;
    final host = _FakeGroupManagementHost(
      repository: _repository((request) async {
        captured = request;
        return http.Response('', 204);
      }),
    );
    final controller = GroupManagementController(host: host);
    addTearDown(controller.dispose);

    final ok = await controller.leaveOrDissolve(
      _session,
      syncDeleteHistory: true,
    );

    expect(ok, isTrue);
    expect(captured.method, 'DELETE');
    expect(captured.url.queryParameters['sync'], 'true');
    expect(host.removedSession, _session);
    expect(controller.message, '群聊已解散');
  });

  test('non-owner uses quit endpoint', () async {
    late http.Request captured;
    final host = _FakeGroupManagementHost(
      currentUserId: 8,
      repository: _repository((request) async {
        captured = request;
        return http.Response('', 204);
      }, userId: 8),
    );
    final controller = GroupManagementController(host: host);
    addTearDown(controller.dispose);

    final ok = await controller.leaveOrDissolve(
      _session,
      syncDeleteHistory: true,
    );

    expect(ok, isTrue);
    expect(captured.method, 'PUT');
    expect(captured.url.path, '/api/v1/users/8/groups/42/quit');
    expect(host.removedSession, _session);
    expect(controller.message, '已退出群聊');
  });

  test('stale selection discards a successful result', () async {
    final host = _FakeGroupManagementHost(
      repository: _repository((request) async {
        return http.Response('', 204);
      }),
    )..currentSelection = false;
    final controller = GroupManagementController(host: host);
    addTearDown(controller.dispose);

    final ok = await controller.renameGroup(_session, 'New Name');

    expect(ok, isFalse);
    expect(host.appliedName, isNull);
    expect(controller.status.name, 'idle');
  });
}

const _session = SessionRef(id: 42, type: SessionType.group);

ChatRepository _repository(
  Future<http.Response> Function(http.Request request) handler, {
  int userId = 7,
}) {
  return ChatRepository(
    XYApiClient(
      session: AuthSession(jwt: 'jwt-token', userId: userId, claims: const {}),
      httpClient: MockClient(handler),
    ),
  );
}

class _FakeGroupManagementHost implements GroupManagementHost {
  _FakeGroupManagementHost({required this.repository, this.currentUserId = 7});

  @override
  ChatRepository? repository;
  @override
  int currentUserId;
  @override
  int selectionVersion = 1;
  bool currentSelection = true;
  String? appliedName;
  Set<int> appliedJoined = {};
  Set<int> appliedRemoved = {};
  SessionRef? removedSession;

  final group = const GroupInfo(
    id: 42,
    type: 'TMP',
    name: 'Class Group',
    creator: 7,
    tags: [],
    members: [
      GroupMember(userId: 7, joinTime: 1, leaveTime: 0, status: 'OK'),
      GroupMember(userId: 3, joinTime: 1, leaveTime: 0, status: 'OK'),
    ],
  );

  @override
  GroupInfo? groupFor(SessionRef session) => session == _session ? group : null;

  @override
  bool isCurrentSelection(SessionRef session, int selectionVersion) {
    return currentSelection && session == _session && selectionVersion == 1;
  }

  @override
  void applyGroupUpdate(
    SessionRef session, {
    required String name,
    Iterable<int> joinedMemberIds = const [],
    Iterable<int> removedMemberIds = const [],
  }) {
    appliedName = name;
    appliedJoined = joinedMemberIds.toSet();
    appliedRemoved = removedMemberIds.toSet();
  }

  @override
  Future<void> removeGroupSession(SessionRef session) async {
    removedSession = session;
  }

  @override
  Future<void> refreshBootstrapQuietly() async {}
}
