import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/core/xy_exception.dart';
import 'package:my_resp/data/contact_tools_models.dart';
import 'package:my_resp/data/message_forwarding.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/note_message.dart';
import 'package:my_resp/data/read_receipts.dart';
import 'package:my_resp/data/xy_api_client.dart';

void main() {
  test('sendMessage posts signed request body', () async {
    late Uri capturedUri;
    late Map<String, Object?> capturedBody;

    final client = MockClient((request) async {
      capturedUri = request.url;
      capturedBody = jsonDecode(request.body) as Map<String, Object?>;

      return http.Response(
        jsonEncode({
          'fromId': 7,
          'sessionId': 42,
          'toId': 42,
          'sessionType': 'GROUP',
          'token': capturedBody['token'],
          'msgId': 100,
          'type': capturedBody['msgType'],
          'content': capturedBody['msgContent'],
          'createdTime': capturedBody['createTime'],
          'status': 'OK',
          'extend': '',
          'sendTime': 123456,
          'flag': 0,
          'read': true,
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final sent = await api.sendMessage(
      const SessionRef(id: 42, type: SessionType.group),
      ChatMessageSendRequest.text(
        session: const SessionRef(id: 42, type: SessionType.group),
        content: 'hello',
        token: 'token-1',
        createTime: 123456,
      ),
    );

    expect(capturedUri.path, '/api/v1/users/7/sessions/42/messages/');
    expect(capturedUri.queryParameters['t'], isNotEmpty);
    expect(capturedUri.queryParameters['sign'], isNotEmpty);
    expect(capturedBody['msgType'], 'GROUP_TEXT');
    expect(capturedBody['sessionType'], 1);
    expect(capturedBody['msgContent'], 'hello');
    expect(capturedBody['token'], 'token-1');
    expect(sent.msgId, 100);
    expect(sent.content, 'hello');
  });

  test('sendMessage can override the default request timeout', () async {
    late Map<String, Object?> capturedBody;

    final client = MockClient((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      capturedBody = jsonDecode(request.body) as Map<String, Object?>;
      return http.Response(
        jsonEncode({
          'fromId': 7,
          'sessionId': 42,
          'toId': 42,
          'sessionType': 'GROUP',
          'token': capturedBody['token'],
          'msgId': 101,
          'type': capturedBody['msgType'],
          'content': capturedBody['msgContent'],
          'createdTime': capturedBody['createTime'],
          'status': 'OK',
          'extend': '',
          'sendTime': 123456,
          'flag': 0,
          'read': true,
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
      timeout: const Duration(milliseconds: 1),
    );

    final sent = await api.sendMessage(
      const SessionRef(id: 42, type: SessionType.group),
      ChatMessageSendRequest.text(
        session: const SessionRef(id: 42, type: SessionType.group),
        content: 'slow metadata',
        token: 'token-2',
        createTime: 123456,
      ),
      timeout: const Duration(milliseconds: 200),
    );

    expect(sent.msgId, 101);
    expect(capturedBody['msgContent'], 'slow metadata');
  });

  test('forwardSingleMessage posts XY single forward body', () async {
    late Uri capturedUri;
    late Map<String, Object?> capturedBody;

    final client = MockClient((request) async {
      capturedUri = request.url;
      capturedBody = jsonDecode(request.body) as Map<String, Object?>;

      return http.Response(
        jsonEncode({
          'responses': [
            {
              'errMessage': '',
              'success': true,
              'token': 'token-forward',
              'message': {
                'fromId': 7,
                'sessionId': 42,
                'toId': 42,
                'sessionType': 'GROUP',
                'token': 'token-forward',
                'msgId': 200,
                'type': 'GROUP_TEXT',
                'content': 'hello',
                'createdTime': 123456,
                'status': 'OK',
                'extend': '',
                'sendTime': 123456,
                'flag': 0,
                'read': false,
              },
            },
          ],
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final response = await api.forwardSingleMessage(
      const SingleForwardRequest(
        message: ForwardMessagePayload(
          msgType: 'SINGLE_TEXT',
          msgContent: 'hello',
        ),
        sessions: [
          SingleForwardTarget(
            session: SessionRef(id: 42, type: SessionType.group),
            token: 'token-forward',
          ),
        ],
      ),
    );

    expect(capturedUri.path, '/api/v2/users/7/forward/single');
    expect(capturedUri.queryParameters['t'], isNotEmpty);
    expect(capturedUri.queryParameters['sign'], isNotEmpty);
    expect(capturedBody['messages'], {
      'msgContent': 'hello',
      'msgType': 'SINGLE_TEXT',
    });
    expect(capturedBody['sessions'], [
      {
        'sessionType': 'GROUP',
        'sessionId': '42',
        'createNoticeGroup': false,
        'token': 'token-forward',
      },
    ]);
    expect(capturedBody['noticeGroup'], isNull);
    expect(capturedBody['async'], isFalse);
    expect(response.results.single.message?.msgId, 200);
  });

  test('sendMessage timeout reports request phase', () async {
    final client = MockClient((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      return http.Response('{}', 200);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
      timeout: const Duration(milliseconds: 1),
    );

    await expectLater(
      api.sendMessage(
        const SessionRef(id: 42, type: SessionType.group),
        ChatMessageSendRequest.text(
          session: const SessionRef(id: 42, type: SessionType.group),
          content: 'slow metadata',
          token: 'token-2',
          createTime: 123456,
        ),
      ),
      throwsA(
        isA<XYApiException>()
            .having((error) => error.message, 'message', contains('POST 请求超时'))
            .having(
              (error) => error.uri?.path,
              'uri.path',
              '/api/v1/users/7/sessions/42/messages/',
            ),
      ),
    );
  });

  test(
    'getSpecificContacts posts comma separated userIds like XY app',
    () async {
      late Uri capturedUri;
      late Map<String, Object?> capturedBody;

      final client = MockClient((request) async {
        capturedUri = request.url;
        capturedBody = jsonDecode(request.body) as Map<String, Object?>;

        return http.Response(
          jsonEncode([
            {
              'id': 3,
              'name': 'Teacher',
              'avatar': 'https://files.example.test/avatar.png',
              'roles': ['teacher'],
              'joinedClasses': [
                {'schoolName': 'School', 'departmentName': 'Class A'},
              ],
              'profileTitleDto': {'title': 'Head Teacher'},
            },
            {
              'userId': 4,
              'name': 'Student',
              'roles': ['student'],
              'joinClasses': [
                {'schoolName': 'School', 'className': 'Class B'},
              ],
            },
          ]),
          200,
        );
      });

      final api = XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      );

      final profiles = await api.getSpecificContacts([3, 4, 3]);

      expect(capturedUri.path, '/api/v1/users/7/contacts/specific');
      expect(capturedUri.queryParameters['t'], isNotEmpty);
      expect(capturedUri.queryParameters['sign'], isNotEmpty);
      expect(capturedBody['userIds'], '3,4,');
      expect(profiles.map((profile) => profile.userId), [3, 4]);
      expect(profiles.first.name, 'Teacher');
      expect(profiles.first.className, 'Class A');
      expect(profiles.first.remarkName, 'Head Teacher');
      expect(profiles.last.className, 'Class B');
    },
  );

  test(
    'checkMessageReadStatus posts XY status endpoint with sessionType',
    () async {
      late Uri capturedUri;
      late Map<String, Object?> capturedBody;

      final client = MockClient((request) async {
        capturedUri = request.url;
        capturedBody = jsonDecode(request.body) as Map<String, Object?>;
        return http.Response(
          jsonEncode({
            'lastReadMsgId': 88,
            'readMsgIds': [90],
          }),
          200,
        );
      });

      final api = XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      );

      final status = await api.checkMessageReadStatus(
        const SessionRef(id: 42, type: SessionType.single),
        voiceMessages: const [
          VoiceReadProbe(msgId: 91, createdDate: 1777868613656),
        ],
      );

      expect(capturedUri.path, '/api/v1/users/7/sessions/42/messages/status');
      expect(capturedUri.queryParameters['sessionType'], 'SINGLE');
      expect(capturedUri.queryParameters['t'], isNotEmpty);
      expect(capturedUri.queryParameters['sign'], isNotEmpty);
      expect(capturedBody['messages'], [
        {'msgId': 91, 'createdDate': 1777868613656},
      ]);
      expect(status.lastReadMsgId, 88);
      expect(status.readMsgIds, {90});
    },
  );

  test('getUnreadMessages uses XY unread endpoint', () async {
    late Uri capturedUri;

    final client = MockClient((request) async {
      capturedUri = request.url;
      return http.Response(
        jsonEncode({
          'version': 1777868613656,
          'totalCounter': 2,
          'unreadInfoList': [
            {
              'sessionId': 42,
              'sessionType': 'GROUP',
              'unreadCount': 2,
              'latestMsgId': 100,
              'latestMsgType': 'GROUP_TEXT',
              'latestMsgContent': 'hello',
              'latestMsgCreatedDate': 1777868613656,
              'latestMsgFromUserId': 3,
              'latestMsgStatus': 'OK',
              'latestMsgToken': 'token-100',
              'latestMsgExtend': '',
              'latestMsgFlag': 0,
            },
          ],
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final unread = await api.getUnreadMessages(version: -1);

    expect(capturedUri.path, '/api/v2/users/7/messages/unread');
    expect(capturedUri.queryParameters['version'], '-1');
    expect(capturedUri.queryParameters['t'], isNotEmpty);
    expect(capturedUri.queryParameters['sign'], isNotEmpty);
    expect(unread.sessions.single.unreadCount, 2);
  });

  test('confirmReadMessages patches readAck endpoint', () async {
    late http.Request capturedRequest;

    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response('', 204);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    await api.confirmReadMessages(
      const SessionRef(id: 42, type: SessionType.group),
      maxMsgId: 100,
    );

    expect(capturedRequest.method, 'PATCH');
    expect(
      capturedRequest.url.path,
      '/api/v1/users/7/sessions/42/messages/100/readAck',
    );
    expect(capturedRequest.url.queryParameters['sessionType'], 'GROUP');
    expect(capturedRequest.url.queryParameters['t'], isNotEmpty);
    expect(capturedRequest.url.queryParameters['sign'], isNotEmpty);
    expect(jsonDecode(capturedRequest.body), <String, Object?>{});
  });

  test('revokeMessage patches XY revoke endpoint', () async {
    late http.Request capturedRequest;

    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response('', 204);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    await api.revokeMessage(
      const SessionRef(id: 42, type: SessionType.group),
      ChatMessage.fromJson({
        'fromId': 7,
        'sessionId': 42,
        'toId': 42,
        'sessionType': 'GROUP',
        'token': 'abc',
        'msgId': 100,
        'type': 'GROUP_TEXT',
        'content': 'hello',
        'createdTime': 1777868613656,
        'status': 'OK',
        'extend': '',
        'sendTime': 1777868613656,
        'flag': 0,
        'read': true,
      }),
    );

    expect(capturedRequest.method, 'PATCH');
    expect(
      capturedRequest.url.path,
      '/api/v1/users/7/sessions/42/messages/100/revoke/7',
    );
    expect(capturedRequest.url.queryParameters['sessionType'], 'GROUP');
    expect(capturedRequest.url.queryParameters['resourceId'], '');
    expect(capturedRequest.url.queryParameters['t'], isNotEmpty);
    expect(capturedRequest.url.queryParameters['sign'], isNotEmpty);
    expect(capturedRequest.body, isEmpty);
  });

  test('uploadFile uses dedicated upload timeout', () async {
    final client = MockClient.streaming((request, bodyStream) async {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await bodyStream.drain<void>();
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({
              'status': 1000,
              'message': 'OK',
              'uploadFileDTO': {'fileId': 'https://files.example.test/a.txt'},
            }),
          ),
        ),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
      timeout: const Duration(milliseconds: 1),
      uploadTimeout: const Duration(milliseconds: 200),
    );

    final url = await api.uploadFile(
      fileName: 'a.txt',
      bytes: utf8.encode('abc'),
    );

    expect(url, 'https://files.example.test/a.txt');
  });

  test('uploadFile derives folder from injected clock', () async {
    late http.BaseRequest capturedRequest;
    final client = MockClient.streaming((request, bodyStream) async {
      capturedRequest = request;
      await bodyStream.drain<void>();
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({
              'status': 1000,
              'message': 'OK',
              'uploadFileDTO': {'fileId': 'https://files.example.test/a.txt'},
            }),
          ),
        ),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
      now: () => DateTime(2024, 3, 7),
    );

    await api.uploadFile(fileName: 'a.txt', bytes: utf8.encode('abc'));

    expect(capturedRequest.headers['Folder'], 'arespunc/20240307');
  });

  test('uploadFile timeout reports upload phase', () async {
    final client = MockClient.streaming((request, bodyStream) async {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      await bodyStream.drain<void>();
      return http.StreamedResponse(Stream.value(utf8.encode('{}')), 200);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
      uploadTimeout: const Duration(milliseconds: 1),
    );

    await expectLater(
      api.uploadFile(fileName: 'a.txt', bytes: utf8.encode('abc')),
      throwsA(
        isA<XYApiException>().having(
          (error) => error.message,
          'message',
          contains('文件上传超时'),
        ),
      ),
    );
  });

  test('createNote posts XY note add request and parses noteId', () async {
    late http.Request capturedRequest;
    late Map<String, Object?> capturedBody;

    final client = MockClient((request) async {
      capturedRequest = request;
      capturedBody = jsonDecode(request.body) as Map<String, Object?>;
      return http.Response(jsonEncode({'noteId': 123}), 200);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final noteId = await api.createNote(
      const NoteCreateRequest(
        sourceId: 0,
        aiChatId: 0,
        url: 'https://files.example.test/note_strokes.json',
        version: 1777868613656,
        imageUrl: 'https://files.example.test/note.png',
        extend:
            '{"mDensity":2.0,"screenWidth":390,"screenHeight":844,"leftMargin":0,"topMargin":0,"width":640,"height":864}',
        sessionType: 'GROUP',
        toId: '42',
        isUpdate: false,
      ),
    );

    expect(capturedRequest.method, 'POST');
    expect(capturedRequest.url.path, '/api/pub/v1/user/7/note/add');
    expect(capturedRequest.url.queryParameters['t'], isNotEmpty);
    expect(capturedRequest.url.queryParameters['sign'], isNotEmpty);
    expect(capturedBody, {
      'sourceId': 0,
      'aiChatId': 0,
      'url': 'https://files.example.test/note_strokes.json',
      'version': 1777868613656,
      'imageUrl': 'https://files.example.test/note.png',
      'extend':
          '{"mDensity":2.0,"screenWidth":390,"screenHeight":844,"leftMargin":0,"topMargin":0,"width":640,"height":864}',
      'sessionType': 'GROUP',
      'toId': '42',
      'isUpdate': false,
      'aiAnswers': const <Object?>[],
      'forwardNoteId': -1,
    });
    expect(noteId, 123);
  });

  test('getNoteHistories requests XY note histories', () async {
    late http.Request capturedRequest;
    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response(
        jsonEncode({
          'histories': [
            {
              'noteId': 123,
              'url': 'https://files.example.test/strokes.txt',
              'imageUrl': 'https://files.example.test/note.png',
              'extend': '{}',
              'version': 1777868613656,
              'createTime': 1777868613656,
              'creator': 7,
              'sourceId': 0,
              'aiChatId': 0,
            },
          ],
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final response = await api.getNoteHistories(123, peerId: '42');

    expect(capturedRequest.method, 'GET');
    expect(capturedRequest.url.path, '/api/pub/v1/user/7/note/123');
    expect(capturedRequest.url.queryParameters['peerId'], '42');
    expect(capturedRequest.url.queryParameters['sign'], isNotEmpty);
    expect(
      response.histories.single.url,
      'https://files.example.test/strokes.txt',
    );
    expect(
      response.histories.single.imageUrl,
      'https://files.example.test/note.png',
    );
  });

  test('getGroupMembersAcks parses member max read ids', () async {
    late Uri capturedUri;

    final client = MockClient((request) async {
      capturedUri = request.url;
      return http.Response(
        jsonEncode({
          'acks': [
            {'userId': 3, 'msgId': 100},
            {'userId': 4, 'msgId': 101},
          ],
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final acks = await api.getGroupMembersAcks(
      const SessionRef(id: 42, type: SessionType.group),
    );

    expect(capturedUri.path, '/api/v1/7/group/42/acks');
    expect(capturedUri.queryParameters['t'], isNotEmpty);
    expect(capturedUri.queryParameters['sign'], isNotEmpty);
    expect(acks.acks.map((ack) => ack.userId), [3, 4]);
    expect(acks.acks.map((ack) => ack.msgId), [100, 101]);
  });

  test('setSessionPinned uses XY PATCH top endpoint', () async {
    late http.Request capturedRequest;

    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response(jsonEncode({'topSortTime': 1777868613656}), 200);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final topSortTime = await api.setSessionPinned(
      const SessionRef(id: 42, type: SessionType.group),
      true,
    );

    expect(capturedRequest.method, 'PATCH');
    expect(capturedRequest.url.path, '/api/v1/users/7/sessions/42/top');
    expect(capturedRequest.url.queryParameters['sessionType'], 'GROUP');
    expect(capturedRequest.url.queryParameters['t'], isNotEmpty);
    expect(capturedRequest.url.queryParameters['sign'], isNotEmpty);
    expect(capturedRequest.body, isEmpty);
    expect(topSortTime, 1777868613656);
  });

  test('setSessionPinned uses XY DELETE top endpoint', () async {
    late http.Request capturedRequest;

    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response('', 204);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final topSortTime = await api.setSessionPinned(
      const SessionRef(id: 42, type: SessionType.single),
      false,
    );

    expect(capturedRequest.method, 'DELETE');
    expect(capturedRequest.url.path, '/api/v1/users/7/sessions/42/top');
    expect(capturedRequest.url.queryParameters['sessionType'], 'SINGLE');
    expect(capturedRequest.body, isEmpty);
    expect(topSortTime, 0);
  });

  test('setSessionMuted uses group notifications endpoint', () async {
    late http.Request capturedRequest;

    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response('{}', 200);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    await api.setSessionMuted(
      const SessionRef(id: 42, type: SessionType.group),
      true,
    );

    expect(capturedRequest.method, 'PATCH');
    expect(
      capturedRequest.url.path,
      '/api/v1/users/7/sessions/42/notifications',
    );
    expect(capturedRequest.url.queryParameters['muteNotifications'], 'OPEN');
    expect(capturedRequest.body, isEmpty);
  });

  test('setSessionMuted uses single shield and cancel endpoints', () async {
    final requests = <http.Request>[];

    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('{}', 200);
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    await api.setSessionMuted(
      const SessionRef(id: 42, type: SessionType.single),
      true,
    );
    await api.setSessionMuted(
      const SessionRef(id: 42, type: SessionType.single),
      false,
    );

    expect(requests.first.method, 'POST');
    expect(requests.first.url.path, '/api/v1/users/7/shields/');
    expect(jsonDecode(requests.first.body), {
      'peerIds': [42],
    });

    expect(requests.last.method, 'PATCH');
    expect(requests.last.url.path, '/api/v1/users/7/shields/cancel');
    expect(jsonDecode(requests.last.body), {
      'peerIds': [42],
    });
  });

  test('searchContacts uses XY users search query params', () async {
    late http.Request capturedRequest;

    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response(
        jsonEncode({
          'content': [
            {
              'id': 123456,
              'name': 'Student',
              'column1': 'School',
              'column2': 'Class',
              'column3': '',
              'roles': ['student'],
            },
          ],
          'hasNext': false,
          'number': 0,
          'numberOfElements': 1,
          'totalElements': 1,
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final response = await api.searchContacts('123456');

    expect(capturedRequest.method, 'GET');
    expect(capturedRequest.url.path, '/api/v1/users/search');
    expect(capturedRequest.headers['UserId'], '7');
    expect(capturedRequest.url.queryParameters['keywords'], '123456');
    expect(capturedRequest.url.queryParameters['page'], '0');
    expect(capturedRequest.url.queryParameters['size'], '10');
    expect(response.content.single.id, 123456);
  });

  test('sendFriendRequest posts AddFriendsReqBean body', () async {
    late http.Request capturedRequest;
    late Map<String, Object?> capturedBody;

    final client = MockClient((request) async {
      capturedRequest = request;
      capturedBody = jsonDecode(request.body) as Map<String, Object?>;
      return http.Response(
        jsonEncode([
          {
            'id': 'req-1',
            'sourceId': 7,
            'sourceName': 'Self',
            'targetId': 123456,
            'targetName': 'Student',
            'createdDate': 1777868613656,
            'status': 0,
            'msg': '',
            'success': true,
            'deleted': false,
            'read': false,
          },
        ]),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final requests = await api.sendFriendRequest(123456);

    expect(capturedRequest.method, 'POST');
    expect(capturedRequest.url.path, '/api/v1/users/7/friends/requests/');
    expect(capturedBody['friendIds'], [123456]);
    expect(requests.single.status, FriendRequestStatus.pending);
  });

  test('getFriendRequests uses XY list query params', () async {
    late http.Request capturedRequest;

    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response(
        jsonEncode({
          'currentTime': 1777868613656,
          'requests': [
            {
              'id': 'req-1',
              'sourceId': 3,
              'sourceName': 'Teacher',
              'targetId': 7,
              'targetName': 'Self',
              'createdDate': 1777868613656,
              'status': 0,
              'msg': 'hi',
              'success': false,
              'deleted': false,
              'read': false,
            },
          ],
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final response = await api.getFriendRequests(lastTime: -1);

    expect(capturedRequest.method, 'GET');
    expect(capturedRequest.url.path, '/api/v1/users/7/friends/requests/');
    expect(capturedRequest.url.queryParameters['lastTime'], '-1');
    expect(capturedRequest.url.queryParameters['userId'], '7');
    expect(capturedRequest.url.queryParameters['isAll'], 'true');
    expect(response.requests.single.canAgree(7), isTrue);
  });

  test('agreeFriendRequest puts request agree endpoint', () async {
    late http.Request capturedRequest;

    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response(
        jsonEncode({
          'id': 'req-1',
          'sourceId': 3,
          'sourceName': 'Teacher',
          'targetId': 7,
          'targetName': 'Self',
          'createdDate': 1777868613656,
          'status': 1,
          'msg': '',
          'success': true,
          'deleted': false,
          'read': true,
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final request = await api.agreeFriendRequest('req-1');

    expect(capturedRequest.method, 'PUT');
    expect(
      capturedRequest.url.path,
      '/api/v1/users/7/friends/requests/req-1/agree',
    );
    expect(capturedRequest.body, isEmpty);
    expect(request.status, FriendRequestStatus.verified);
  });

  test('createChatGroup posts XY group body', () async {
    late http.Request capturedRequest;
    late Map<String, Object?> capturedBody;

    final client = MockClient((request) async {
      capturedRequest = request;
      capturedBody = jsonDecode(request.body) as Map<String, Object?>;
      return http.Response(
        jsonEncode({
          'id': 99,
          'name': 'Study Group',
          'avatar': '',
          'creator': 7,
          'createAt': 1777868613656,
          'tags': [
            {'key': 'groupType', 'value': '3'},
          ],
        }),
        200,
      );
    });

    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    final group = await api.createChatGroup(
      name: 'Study Group',
      type: chatGroupMenuType,
      groupType: defaultCreateGroupType,
      memberIds: [7, 3, 4],
    );

    expect(capturedRequest.method, 'POST');
    expect(capturedRequest.url.path, '/api/v1/users/7/groups/');
    expect(capturedBody['type'], 'TMP');
    expect(capturedBody['name'], 'Study Group');
    expect(capturedBody['creator'], 7);
    expect(capturedBody['members'], [7, 3, 4]);
    expect(capturedBody['tags'], [
      {'key': 'groupType', 'value': '3'},
    ]);
    expect(group.id, 99);
  });

  test('updateChatGroup patches XY group body', () async {
    late http.Request capturedRequest;
    late Map<String, Object?> capturedBody;
    final client = MockClient((request) async {
      capturedRequest = request;
      capturedBody = jsonDecode(request.body) as Map<String, Object?>;
      return http.Response('', 204);
    });
    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    await api.updateChatGroup(
      groupId: 42,
      name: 'Renamed Group',
      joinedMemberIds: [3, 3, 4],
      removedMemberIds: [4, 5],
    );

    expect(capturedRequest.method, 'PATCH');
    expect(capturedRequest.url.path, '/api/v1/users/7/groups/42');
    expect(capturedRequest.url.queryParameters['sign'], isNotEmpty);
    expect(capturedBody, {
      'name': 'Renamed Group',
      'joinedMembers': [3],
      'removedMembers': [4, 5],
    });
  });

  test('deleteChatGroup sends sync query with no body', () async {
    late http.Request capturedRequest;
    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response('', 204);
    });
    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    await api.deleteChatGroup(42, sync: true);

    expect(capturedRequest.method, 'DELETE');
    expect(capturedRequest.url.path, '/api/v1/users/7/groups/42');
    expect(capturedRequest.url.queryParameters['sync'], 'true');
    expect(capturedRequest.body, isEmpty);
  });

  test('quitChatGroup puts an empty JSON object', () async {
    late http.Request capturedRequest;
    final client = MockClient((request) async {
      capturedRequest = request;
      return http.Response('"ok"', 200);
    });
    final api = XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );

    await api.quitChatGroup(42);

    expect(capturedRequest.method, 'PUT');
    expect(capturedRequest.url.path, '/api/v1/users/7/groups/42/quit');
    expect(jsonDecode(capturedRequest.body), <String, Object?>{});
  });
}
