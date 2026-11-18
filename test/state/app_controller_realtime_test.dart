import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/bootstrap_data.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/realtime/realtime_client.dart';
import 'package:my_resp/data/realtime/realtime_message.dart';
import 'package:my_resp/state/app_controller.dart';

void main() {
  test(
    'realtime message event refreshes home threads and selected chat',
    () async {
      final realtime = _FakeRealtimeConnection();
      final controller = _RealtimeTestController(realtime)..seed();

      controller.startRealtimeForTesting(
        AuthSession.fromJwt(_jwt({'uid': '7', 'did': 'device'})),
      );

      realtime.add(
        const RealtimeEvent(
          kind: RealtimeEventKind.messageUpdated,
          session: SessionRef(id: 42, type: SessionType.group),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 650));

      expect(controller.bootstrapQuietRefreshes, 1);
      expect(controller.latestMessageRefreshes, 1);
      expect(realtime.connected, isTrue);

      controller.dispose();
    },
  );

  test('realtime event for another thread refreshes home only', () async {
    final realtime = _FakeRealtimeConnection();
    final controller = _RealtimeTestController(realtime)..seed();

    controller.startRealtimeForTesting(AuthSession.fromJwt(_jwt({'uid': '7'})));

    realtime.add(
      const RealtimeEvent(
        kind: RealtimeEventKind.messageUpdated,
        session: SessionRef(id: 9, type: SessionType.single),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 650));

    expect(controller.bootstrapQuietRefreshes, 1);
    expect(controller.latestMessageRefreshes, 0);

    controller.dispose();
  });
}

class _RealtimeTestController extends AppController {
  _RealtimeTestController(_FakeRealtimeConnection realtime)
    : super(realtimeFactory: (_) => realtime);

  int bootstrapLoads = 0;
  int bootstrapQuietRefreshes = 0;
  int latestMessageRefreshes = 0;

  void seed() {
    auth.authStatus = AuthStatus.signedIn;
    bootstrap.bootstrapData = _bootstrapData();
    selectedThread = bootstrap.bootstrapData!.threads.first;
  }

  @override
  Future<void> loadBootstrap({bool cacheFirst = true}) async {
    bootstrapLoads += 1;
    bootstrap.bootstrapData = _bootstrapData();
    selectedThread = bootstrap.bootstrapData!.threads.first;
    auth.authStatus = AuthStatus.signedIn;
    notifyListeners();
  }

  @override
  Future<void> refreshBootstrapQuietly() async {
    bootstrapQuietRefreshes += 1;
    bootstrap.bootstrapData = _bootstrapData();
    notifyListeners();
  }

  @override
  Future<void> loadLatestMessages({bool quiet = false}) async {
    latestMessageRefreshes += 1;
  }

  BootstrapData _bootstrapData() {
    return const BootstrapData(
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
          title: 'Group',
          subtitle: '',
          avatarUrl: '',
          membersCount: 2,
        ),
      ],
    );
  }
}

class _FakeRealtimeConnection implements RealtimeConnection {
  final _events = StreamController<RealtimeEvent>.broadcast();
  var connected = false;
  var closed = false;

  @override
  Stream<RealtimeEvent> get events => _events.stream;

  @override
  void connect() {
    connected = true;
  }

  void add(RealtimeEvent event) => _events.add(event);

  @override
  Future<void> close() async {
    closed = true;
    await _events.close();
  }
}

String _jwt(Map<String, Object?> payload) {
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encoded.signature';
}
