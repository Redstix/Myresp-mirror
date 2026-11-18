import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show StreamedResponse;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/contact_tools_models.dart';
import 'package:my_resp/data/full_message_cache.dart';
import 'package:my_resp/data/local/app_database.dart';
import 'package:my_resp/data/local/home_cache_store.dart';
import 'package:my_resp/data/local/message_cache_store.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/note_message.dart';
import 'package:my_resp/data/upload_progress.dart';
import 'package:my_resp/data/video_thumbnail_generator.dart';
import 'package:my_resp/data/xy_api_client.dart';
import 'package:drift/native.dart';

void main() {
  test(
    'bootstrap enriches threads with recent session preview and ordering',
    () async {
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v2/users/7/sessions/recent') {
          return _jsonResponse({
            'lastTime': 400,
            'sessions': [
              {
                'sessionId': 42,
                'type': 'GROUP',
                'status': 'OK',
                'updateTime': 100,
                'topSortTime': 400,
                'isTop': 1,
                'muteNotifications': 'OPEN',
                'latestMsgId': 10,
                'latestMsgType': 'GROUP_TEXT',
                'latestMsgContent': 'group latest',
                'latestMsgCreatedDate': 200,
                'latestMsgFromUserId': 3,
                'latestMsgStatus': 'OK',
                'latestMsgToken': 'g-token',
                'latestMsgSendTime': 210,
              },
              {
                'sessionId': 3,
                'type': 'SINGLE',
                'status': 'OK',
                'updateTime': 300,
                'isTop': 0,
                'latestMsgId': 11,
                'latestMsgType': 'SINGLE_TEXT',
                'latestMsgContent': 'single latest',
                'latestMsgCreatedDate': 300,
                'latestMsgFromUserId': 3,
                'latestMsgStatus': 'OK',
                'latestMsgToken': 's-token',
                'latestMsgSendTime': 310,
              },
            ],
          });
        }
        if (path == '/api/v2/users/7/messages/unread') {
          return _jsonResponse({
            'version': 500,
            'totalCounter': 4,
            'unreadInfoList': [
              {
                'sessionId': 42,
                'sessionType': 'GROUP',
                'unreadCount': 4,
                'latestMsgId': 12,
                'latestMsgType': 'GROUP_TEXT',
                'latestMsgContent': 'group unread',
                'latestMsgCreatedDate': 250,
                'latestMsgFromUserId': 3,
                'latestMsgStatus': 'OK',
                'latestMsgToken': 'unread-token',
                'latestMsgExtend': '',
                'latestMsgFlag': 0,
              },
            ],
          });
        }
        if (path == '/api/v2/users/7/contacts/') {
          return _jsonResponse(_contactsResponse());
        }
        if (path == '/api/v1/users/7/groups/info') {
          return _jsonResponse(_groupsResponse());
        }
        return http.Response('unexpected $path', 404);
      });

      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
      );

      final data = await repository.bootstrap();

      expect(data.threads.map((thread) => thread.session.storageKey), [
        'GROUP:42',
        'SINGLE:3',
      ]);
      expect(data.threads.first.pinned, isTrue);
      expect(data.threads.first.muted, isTrue);
      expect(data.threads.first.unreadCount, 4);
      expect(data.threads.first.preview, 'group unread');
      expect(data.threads.last.preview, 'single latest');
    },
  );

  test('bootstrap fetches missing group member contact profiles', () async {
    late Map<String, Object?> capturedSpecificBody;

    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v2/users/7/sessions/recent') {
        return _jsonResponse({'lastTime': 0, 'sessions': []});
      }
      if (path == '/api/v2/users/7/contacts/') {
        return _jsonResponse(_contactsResponse(includeTeacher: false));
      }
      if (path == '/api/v1/users/7/groups/info') {
        return _jsonResponse(_groupsResponse());
      }
      if (path == '/api/v1/users/7/contacts/specific') {
        capturedSpecificBody = jsonDecode(request.body) as Map<String, Object?>;
        return _jsonResponse([
          {
            'id': 3,
            'name': 'Teacher',
            'avatar': 'https://files.example.test/t.png',
            'roles': ['teacher'],
            'joinClasses': [
              {'schoolName': 'School', 'className': 'Class Group'},
            ],
            'profileTitleDto': {'title': 'Math Lead'},
          },
        ]);
      }
      return http.Response('unexpected $path', 404);
    });

    final repository = ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
    );

    final data = await repository.bootstrap();

    expect(capturedSpecificBody['userIds'], '3,');
    expect(data.contacts.users, isEmpty);
    expect(data.contactDirectory[3]?.displayName, 'Teacher');
    expect(data.contactDirectory[3]?.schoolName, 'School');
    expect(data.contactDirectory[3]?.className, 'Class Group');
    expect(data.contactDirectory[3]?.remarkName, 'Math Lead');
    expect(data.contactDirectory[7]?.displayName, 'Self');
  });

  test(
    'bootstrap writes home cache and falls back to it when offline',
    () async {
      var offline = false;
      final client = MockClient((request) async {
        if (offline) throw const SocketException('offline');
        final path = request.url.path;
        if (path == '/api/v2/users/7/sessions/recent') {
          return _jsonResponse({
            'lastTime': 400,
            'sessions': [
              {
                'sessionId': 42,
                'type': 'GROUP',
                'status': 'OK',
                'updateTime': 100,
                'topSortTime': 400,
                'isTop': 1,
                'muteNotifications': 'OPEN',
                'latestMsgId': 10,
                'latestMsgType': 'GROUP_TEXT',
                'latestMsgContent': 'cached group latest',
                'latestMsgCreatedDate': 200,
                'latestMsgFromUserId': 3,
                'latestMsgStatus': 'OK',
                'latestMsgToken': 'g-token',
                'latestMsgSendTime': 210,
              },
            ],
          });
        }
        if (path == '/api/v2/users/7/messages/unread') {
          return _jsonResponse({'version': 500, 'totalCounter': 0});
        }
        if (path == '/api/v2/users/7/contacts/') {
          return _jsonResponse(_contactsResponse());
        }
        if (path == '/api/v1/users/7/groups/info') {
          return _jsonResponse(_groupsResponse());
        }
        return http.Response('unexpected $path', 404);
      });
      final database = AppDatabase(NativeDatabase.memory());
      final messageCache = MessageCacheStore(database);
      addTearDown(messageCache.close);
      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
        messageCache: messageCache,
        homeCache: HomeCacheStore(database),
      );

      final online = await repository.bootstrap();
      offline = true;
      final cached = await repository.bootstrap();

      expect(online.threads.first.preview, 'cached group latest');
      expect(cached.threads.map((thread) => thread.session.storageKey), [
        'GROUP:42',
        'SINGLE:3',
      ]);
      expect(cached.threads.first.preview, 'cached group latest');
      expect(cached.contactDirectory[7]?.displayName, 'Self');
      expect(cached.groups.groups.single.name, 'Class Group');
    },
  );

  test('clearAccountCache removes cached home bootstrap snapshot', () async {
    var offline = false;
    final client = MockClient((request) async {
      if (offline) throw const SocketException('offline');
      final path = request.url.path;
      if (path == '/api/v2/users/7/sessions/recent') {
        return _jsonResponse({'lastTime': 0, 'sessions': []});
      }
      if (path == '/api/v2/users/7/messages/unread') {
        return _jsonResponse({'version': 0, 'totalCounter': 0});
      }
      if (path == '/api/v2/users/7/contacts/') {
        return _jsonResponse(_contactsResponse());
      }
      if (path == '/api/v1/users/7/groups/info') {
        return _jsonResponse(_groupsResponse());
      }
      return http.Response('unexpected $path', 404);
    });
    final database = AppDatabase(NativeDatabase.memory());
    final messageCache = MessageCacheStore(database);
    addTearDown(messageCache.close);
    final repository = ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
      messageCache: messageCache,
      homeCache: HomeCacheStore(database),
    );

    await repository.bootstrap();
    expect(await repository.getCachedBootstrap(), isNotNull);

    await repository.clearAccountCache();
    offline = true;

    expect(await repository.getCachedBootstrap(), isNull);
    await expectLater(repository.bootstrap(), throwsA(isA<SocketException>()));
  });

  test('sendImageMessage uploads image and sends image chat message', () async {
    final capturedPaths = <String>[];
    final progresses = <UploadProgress>[];
    late Map<String, Object?> capturedBody;

    final client = MockClient.streaming((request, bodyStream) async {
      capturedPaths.add(request.url.path);
      if (request.url.path ==
          '/XHFileServer/file/upload/CA107011/900150983CD24FB0D6963F7D28E17F72') {
        final bodyBytes = await bodyStream.toBytes();
        expect(bodyBytes, isNotEmpty);
        expect(
          request.headers['XueHai-MD5'],
          '900150983CD24FB0D6963F7D28E17F72',
        );
        return _streamedJsonResponse({
          'status': 1000,
          'message': 'OK',
          'uploadFileDTO': {'fileId': 'https://files.example.test/a.png'},
        });
      }

      if (request.url.path == '/api/v1/users/7/sessions/42/messages/') {
        final body = await bodyStream.bytesToString();
        capturedBody = jsonDecode(body) as Map<String, Object?>;
        final content =
            jsonDecode(capturedBody['msgContent']! as String)
                as Map<String, Object?>;
        expect(capturedBody['msgType'], 'GROUP_IMAGE');
        expect(capturedBody['sessionType'], 1);
        expect(capturedBody['resourceId'], '');
        expect(content['serverimg_url'], 'https://files.example.test/a.png');
        expect(content['localimg_url'], '');
        expect(content['img_width'], 320);
        expect(content['img_height'], 240);

        return _streamedJsonResponse({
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
        });
      }

      return StreamedResponse(Stream.value(utf8.encode('unexpected')), 404);
    });

    final repository = ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
    );

    final sent = await repository.sendImageMessage(
      const SessionRef(id: 42, type: SessionType.group),
      fileName: 'a.png',
      bytes: utf8.encode('abc'),
      width: 320,
      height: 240,
      onUploadProgress: progresses.add,
    );

    expect(progresses.map((progress) => progress.label).toSet(), {'正在上传图片'});
    expect(progresses.first.percent, 0);
    expect(progresses.last.percent, 100);
    expect(capturedPaths, [
      '/XHFileServer/file/upload/CA107011/900150983CD24FB0D6963F7D28E17F72',
      '/api/v1/users/7/sessions/42/messages/',
    ]);
    expect(sent.kind, MessageKind.groupImage);
    expect(sent.payload.url, 'https://files.example.test/a.png');
    expect(sent.payload.width, 320);
    expect(sent.payload.height, 240);
  });

  test(
    'sendVideoMessage fails before upload when thumbnail is unavailable',
    () async {
      final directory = await Directory.systemTemp.createTemp('resp_video_');
      addTearDown(() => directory.delete(recursive: true));
      final videoFile = File('${directory.path}/a.mp4');
      await videoFile.writeAsBytes(utf8.encode('video'));

      final capturedPaths = <String>[];

      final client = MockClient((request) async {
        capturedPaths.add(request.url.path);
        return http.Response('unexpected', 500);
      });

      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
      );

      await expectLater(
        repository.sendVideoMessage(
          const SessionRef(id: 42, type: SessionType.group),
          fileName: 'a.mp4',
          path: videoFile.path,
          thumbnail: GeneratedVideoThumbnail(
            fileName: 'a_thumb.jpg',
            bytes: Uint8List(0),
          ),
        ),
        throwsA(isA<VideoThumbnailException>()),
      );

      expect(capturedPaths, isEmpty);
    },
  );

  test(
    'sendVideoMessage uploads thumbnail and uses media timeout for metadata',
    () async {
      final directory = await Directory.systemTemp.createTemp('resp_video_');
      addTearDown(() => directory.delete(recursive: true));
      final videoFile = File('${directory.path}/a.mp4');
      await videoFile.writeAsBytes(utf8.encode('video'));

      final capturedPaths = <String>[];
      final progresses = <UploadProgress>[];
      var uploadCount = 0;
      late Map<String, Object?> capturedBody;

      final client = MockClient.streaming((request, bodyStream) async {
        capturedPaths.add(request.url.path);
        if (request.url.path.startsWith(
          '/XHFileServer/file/upload/CA107011/',
        )) {
          final bodyBytes = await bodyStream.toBytes();
          expect(bodyBytes, isNotEmpty);
          uploadCount += 1;
          return _streamedJsonResponse({
            'status': 1000,
            'message': 'OK',
            'uploadFileDTO': {
              'fileId': uploadCount == 1
                  ? 'https://files.example.test/a_thumb.jpg'
                  : 'https://files.example.test/a.mp4',
            },
          });
        }

        if (request.url.path == '/api/v1/users/7/sessions/42/messages/') {
          final body = await bodyStream.bytesToString();
          capturedBody = jsonDecode(body) as Map<String, Object?>;
          final content =
              jsonDecode(capturedBody['msgContent']! as String)
                  as Map<String, Object?>;
          expect(capturedBody['msgType'], 'GROUP_VIDEO');
          expect(content['serverUrl'], 'https://files.example.test/a.mp4');
          expect(
            content['thumbServerPath'],
            'https://files.example.test/a_thumb.jpg',
          );
          expect(content['localUrl'], videoFile.path);
          expect(content['fileSize'], 5);

          await Future<void>.delayed(const Duration(milliseconds: 30));
          return _streamedJsonResponse({
            'fromId': 7,
            'sessionId': 42,
            'toId': 42,
            'sessionType': 'GROUP',
            'token': capturedBody['token'],
            'msgId': 102,
            'type': capturedBody['msgType'],
            'content': capturedBody['msgContent'],
            'createdTime': capturedBody['createTime'],
            'status': 'OK',
            'extend': '',
            'sendTime': 123456,
            'flag': 0,
            'read': true,
          });
        }

        return StreamedResponse(Stream.value(utf8.encode('unexpected')), 404);
      });

      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
          timeout: const Duration(milliseconds: 1),
          uploadTimeout: const Duration(milliseconds: 200),
        ),
      );

      final sent = await repository.sendVideoMessage(
        const SessionRef(id: 42, type: SessionType.group),
        fileName: 'a.mp4',
        path: videoFile.path,
        thumbnail: GeneratedVideoThumbnail(
          fileName: 'a_thumb.jpg',
          bytes: Uint8List.fromList(utf8.encode('thumb')),
        ),
        onUploadProgress: progresses.add,
      );

      expect(progresses.map((progress) => progress.label).toSet(), {
        '正在上传视频封面',
        '正在上传视频',
        '正在发送视频消息',
      });
      expect(progresses.first.percent, 0);
      expect(progresses.last.percent, 100);
      expect(uploadCount, 2);
      expect(capturedPaths.last, '/api/v1/users/7/sessions/42/messages/');
      expect(sent.payload.url, 'https://files.example.test/a.mp4');
      expect(
        sent.payload.thumbnailUrl,
        'https://files.example.test/a_thumb.jpg',
      );
    },
  );

  test(
    'sendNoteMessage uploads strokes preview creates note and sends note',
    () async {
      final capturedPaths = <String>[];
      final uploadedBodies = <String>[];
      final progresses = <UploadProgress>[];
      var uploadCount = 0;
      late Map<String, Object?> capturedNoteBody;
      late Map<String, Object?> capturedMessageBody;

      final client = MockClient.streaming((request, bodyStream) async {
        capturedPaths.add(request.url.path);
        if (request.url.path.startsWith(
          '/XHFileServer/file/upload/CA107011/',
        )) {
          final bodyBytes = await bodyStream.toBytes();
          expect(bodyBytes, isNotEmpty);
          uploadedBodies.add(utf8.decode(bodyBytes, allowMalformed: true));
          uploadCount += 1;
          return _streamedJsonResponse({
            'status': 1000,
            'message': 'OK',
            'uploadFileDTO': {
              'fileId': uploadCount == 1
                  ? 'https://files.example.test/note_strokes.txt'
                  : 'https://files.example.test/note.png',
            },
          });
        }

        if (request.url.path == '/api/pub/v1/user/7/note/add') {
          final body = await bodyStream.bytesToString();
          capturedNoteBody = jsonDecode(body) as Map<String, Object?>;
          return _streamedJsonResponse({'noteId': 321});
        }

        if (request.url.path == '/api/v1/users/7/sessions/42/messages/') {
          final body = await bodyStream.bytesToString();
          capturedMessageBody = jsonDecode(body) as Map<String, Object?>;
          final content =
              jsonDecode(capturedMessageBody['msgContent']! as String)
                  as Map<String, Object?>;
          expect(capturedMessageBody['msgType'], 'GROUP_NOTE');
          expect(content, {
            'localimg_url': '',
            'serverimg_url': 'https://files.example.test/note.png',
            'img_width': 640,
            'img_height': 864,
            'noteId': 321,
            'shared': true,
            'success': true,
            'filePath': '',
            'msgIds': '',
          });
          return _streamedJsonResponse({
            'fromId': 7,
            'sessionId': 42,
            'toId': 42,
            'sessionType': 'GROUP',
            'token': capturedMessageBody['token'],
            'msgId': 103,
            'type': capturedMessageBody['msgType'],
            'content': capturedMessageBody['msgContent'],
            'createdTime': capturedMessageBody['createTime'],
            'status': 'OK',
            'extend': '',
            'sendTime': 123456,
            'flag': 0,
            'read': true,
          });
        }

        return StreamedResponse(Stream.value(utf8.encode('unexpected')), 404);
      });

      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
        now: () => DateTime.fromMillisecondsSinceEpoch(1777868613656),
      );

      final sent = await repository.sendNoteMessage(
        const SessionRef(id: 42, type: SessionType.group),
        draft: const NoteMessageDraft(
          previewFileName: 'note.png',
          previewBytes: [1, 2, 3, 4],
          width: 640,
          height: 864,
          strokesJson: '{"strokes":[{"points":[{"x":1,"y":2}]}]}',
          extendJson:
              '{"mDensity":2.0,"screenWidth":390,"screenHeight":844,"leftMargin":0,"topMargin":0,"width":640,"height":864}',
        ),
        onUploadProgress: progresses.add,
      );

      expect(capturedPaths, [
        startsWith('/XHFileServer/file/upload/CA107011/'),
        startsWith('/XHFileServer/file/upload/CA107011/'),
        '/api/pub/v1/user/7/note/add',
        '/api/v1/users/7/sessions/42/messages/',
      ]);
      expect(capturedNoteBody, {
        'sourceId': 0,
        'aiChatId': 0,
        'url': 'https://files.example.test/note_strokes.txt',
        'version': 1777868613656,
        'imageUrl': '',
        'extend':
            '{"mDensity":2.0,"screenWidth":390,"screenHeight":844,"leftMargin":0,"topMargin":0,"width":640,"height":864}',
        'sessionType': 'GROUP',
        'toId': '42',
        'isUpdate': false,
        'aiAnswers': const <Object?>[],
        'forwardNoteId': -1,
      });
      expect(progresses.map((progress) => progress.label).toSet(), {
        '正在上传笔迹',
        '正在上传笔记预览',
        '正在创建笔记',
        '正在发送笔记消息',
      });
      expect(uploadCount, 2);
      expect(uploadedBodies.first, contains('&1.0@4@1.5='));
      expect(uploadedBodies.first, contains('#1,2,0.5#'));
      expect(sent.kind, MessageKind.groupNote);
      expect(sent.payload.type, ChatMessagePayloadType.note);
      expect(sent.payload.url, 'https://files.example.test/note.png');
      expect(sent.payload.noteId, 321);
      expect(sent.payload.noteStrokesUrl, isEmpty);
    },
  );

  test(
    'sendNoteMessage sends note background separately from chat thumbnail',
    () async {
      final uploadedNames = <String>[];
      late Map<String, Object?> capturedNoteBody;
      late Map<String, Object?> capturedMessageBody;
      var uploadCount = 0;

      final client = MockClient.streaming((request, bodyStream) async {
        if (request.url.path.startsWith(
          '/XHFileServer/file/upload/CA107011/',
        )) {
          final body = await bodyStream.bytesToString();
          uploadCount += 1;
          final fileNameMatch = RegExp(r'filename="([^"]+)"').firstMatch(body);
          uploadedNames.add(fileNameMatch?.group(1) ?? '');
          return _streamedJsonResponse({
            'status': 1000,
            'message': 'OK',
            'uploadFileDTO': {
              'fileId': switch (uploadCount) {
                1 => 'https://files.example.test/note_strokes.txt',
                2 => 'https://files.example.test/background.png',
                _ => 'https://files.example.test/note_preview.png',
              },
            },
          });
        }

        if (request.url.path == '/api/pub/v1/user/7/note/add') {
          final body = await bodyStream.bytesToString();
          capturedNoteBody = jsonDecode(body) as Map<String, Object?>;
          return _streamedJsonResponse({'noteId': 321});
        }

        if (request.url.path == '/api/v1/users/7/sessions/42/messages/') {
          final body = await bodyStream.bytesToString();
          capturedMessageBody = jsonDecode(body) as Map<String, Object?>;
          return _streamedJsonResponse({
            'fromId': 7,
            'sessionId': 42,
            'toId': 42,
            'sessionType': 'GROUP',
            'token': capturedMessageBody['token'],
            'msgId': 103,
            'type': capturedMessageBody['msgType'],
            'content': capturedMessageBody['msgContent'],
            'createdTime': capturedMessageBody['createTime'],
            'status': 'OK',
            'extend': '',
            'sendTime': 123456,
            'flag': 0,
            'read': true,
          });
        }

        return StreamedResponse(Stream.value(utf8.encode('unexpected')), 404);
      });

      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
        now: () => DateTime.fromMillisecondsSinceEpoch(1777868613656),
      );

      await repository.sendNoteMessage(
        const SessionRef(id: 42, type: SessionType.group),
        draft: const NoteMessageDraft(
          previewFileName: 'note_preview.png',
          previewBytes: [1, 2, 3, 4],
          backgroundFileName: 'background.png',
          backgroundBytes: [5, 6, 7, 8],
          width: 640,
          height: 864,
          strokesJson: '{"strokes":[{"points":[{"x":1,"y":2}]}]}',
          extendJson: '{}',
        ),
      );

      final messageContent =
          jsonDecode(capturedMessageBody['msgContent']! as String)
              as Map<String, Object?>;

      expect(uploadedNames, [
        endsWith('_note_strokes.txt'),
        'background.png',
        'note_preview.png',
      ]);
      expect(
        capturedNoteBody['imageUrl'],
        'https://files.example.test/background.png',
      );
      expect(
        messageContent['serverimg_url'],
        'https://files.example.test/note_preview.png',
      );
    },
  );

  test(
    'revokeMessage patches server and stores revoked message in cache',
    () async {
      late http.Request capturedRequest;

      final client = MockClient((request) async {
        capturedRequest = request;
        return http.Response('', 204);
      });
      final database = AppDatabase(NativeDatabase.memory());
      final cache = MessageCacheStore(database);
      addTearDown(cache.close);
      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
        messageCache: cache,
        now: () => DateTime.fromMillisecondsSinceEpoch(1777868613656),
      );
      final session = const SessionRef(id: 42, type: SessionType.group);
      final message = ChatMessage.fromJson({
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
      });

      final revoked = await repository.revokeMessage(session, message);
      final cached = await repository.getCachedRecentMessages(session);

      expect(capturedRequest.method, 'PATCH');
      expect(
        capturedRequest.url.path,
        '/api/v1/users/7/sessions/42/messages/100/revoke/7',
      );
      expect(capturedRequest.url.queryParameters['sessionType'], 'GROUP');
      expect(revoked.status, 'REVOKE,1777868613656');
      expect(revoked.statusOperator, '7');
      expect(cached.single.status, revoked.status);
      expect(cached.single.statusOperator, '7');
    },
  );

  test(
    'resolveNoteStrokes loads shared note histories in latest view order',
    () async {
      final requestedPaths = <String>[];
      final client = MockClient((request) async {
        requestedPaths.add(request.url.path);
        if (request.url.path == '/api/pub/v1/user/7/note/321') {
          expect(request.url.queryParameters.containsKey('peerId'), isFalse);
          return _jsonResponse({
            'histories': [
              _noteHistory(
                noteId: 323,
                url: 'https://files.example.test/latest_strokes.txt',
              ),
              _noteHistory(
                noteId: 321,
                url: 'https://files.example.test/old_strokes.txt',
              ),
            ],
          });
        }
        if (request.url.toString() ==
            'https://files.example.test/old_strokes.txt') {
          return http.Response(_xyStroke(1, 2, 3, 4), 200);
        }
        if (request.url.toString() ==
            'https://files.example.test/latest_strokes.txt') {
          return http.Response(_xyStroke(9, 10, 11, 12), 200);
        }
        return http.Response('unexpected ${request.url}', 404);
      });
      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
      );
      final payload = ChatMessagePayload.from(
        kind: MessageKind.groupNote,
        content: jsonEncode({
          'serverimg_url': 'https://files.example.test/note.png',
          'img_width': 640,
          'img_height': 864,
          'noteId': 321,
          'shared': true,
        }),
      );

      final document = await repository.resolveNoteStrokes(
        payload,
        session: const SessionRef(id: 42, type: SessionType.group),
      );

      expect(document, isNotNull);
      expect(document!.strokes, hasLength(2));
      expect(document.strokes[0].points.first.dx, 1);
      expect(document.strokes[1].points.first.dx, 9);
      expect(requestedPaths, [
        '/api/pub/v1/user/7/note/321',
        '/old_strokes.txt',
        '/latest_strokes.txt',
      ]);
    },
  );

  test('resolveNoteStrokes sends peerId for non-shared note history', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/pub/v1/user/7/note/321') {
        expect(request.url.queryParameters['peerId'], '42');
        return _jsonResponse({
          'histories': [
            _noteHistory(
              noteId: 321,
              url: 'https://files.example.test/note_strokes.txt',
            ),
          ],
        });
      }
      if (request.url.toString() ==
          'https://files.example.test/note_strokes.txt') {
        return http.Response(_xyStroke(1, 2, 3, 4), 200);
      }
      return http.Response('unexpected ${request.url}', 404);
    });
    final repository = ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
    );
    final payload = ChatMessagePayload.from(
      kind: MessageKind.groupNote,
      content: jsonEncode({
        'serverimg_url': 'https://files.example.test/note.png',
        'img_width': 640,
        'img_height': 864,
        'noteId': 321,
        'shared': false,
      }),
    );

    final document = await repository.resolveNoteStrokes(
      payload,
      session: const SessionRef(id: 42, type: SessionType.group),
    );

    expect(document, isNotNull);
    expect(document!.strokes.single.points.length, 2);
  });

  test(
    'resolveNoteStrokes refreshes note histories for updated versions',
    () async {
      var historyRequests = 0;
      final downloadedPaths = <String>[];
      final client = MockClient((request) async {
        if (request.url.path == '/api/pub/v1/user/7/note/321') {
          historyRequests++;
          return _jsonResponse({
            'histories': [
              if (historyRequests > 1)
                _noteHistory(
                  noteId: 322,
                  url: 'https://files.example.test/new_strokes.txt',
                ),
              _noteHistory(
                noteId: 321,
                url: 'https://files.example.test/old_strokes.txt',
              ),
            ],
          });
        }
        downloadedPaths.add(request.url.path);
        if (request.url.toString() ==
            'https://files.example.test/old_strokes.txt') {
          return http.Response(_xyStroke(1, 2, 3, 4), 200);
        }
        if (request.url.toString() ==
            'https://files.example.test/new_strokes.txt') {
          return http.Response(_xyStroke(9, 10, 11, 12), 200);
        }
        return http.Response('unexpected ${request.url}', 404);
      });
      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
      );
      final payload = ChatMessagePayload.from(
        kind: MessageKind.groupNote,
        content: jsonEncode({
          'serverimg_url': 'https://files.example.test/note.png',
          'img_width': 640,
          'img_height': 864,
          'noteId': 321,
          'shared': true,
        }),
      );

      final first = await repository.resolveNoteStrokes(
        payload,
        session: const SessionRef(id: 42, type: SessionType.group),
      );
      final second = await repository.resolveNoteStrokes(
        payload,
        session: const SessionRef(id: 42, type: SessionType.group),
      );

      expect(first, isNotNull);
      expect(first!.strokes, hasLength(1));
      expect(second, isNotNull);
      expect(second!.strokes, hasLength(2));
      expect(second.strokes[1].points.first.dx, 9);
      expect(historyRequests, 2);
      expect(downloadedPaths, ['/old_strokes.txt', '/new_strokes.txt']);
    },
  );

  test('getLatestMessages stores network messages in local cache', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/v1/users/7/sessions/42/messages');
      return _jsonResponse([
        {
          'fromId': 3,
          'sessionId': 42,
          'toId': 42,
          'sessionType': 'GROUP',
          'token': 'token-1',
          'msgId': 101,
          'type': 'GROUP_TEXT',
          'content': 'cached from network',
          'createdTime': 1777868613656,
          'status': 'OK',
          'extend': '',
          'sendTime': 1777868613656,
          'flag': 0,
          'read': false,
        },
      ]);
    });
    final database = AppDatabase(NativeDatabase.memory());
    final cache = MessageCacheStore(database);
    addTearDown(cache.close);
    final repository = ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
      messageCache: cache,
    );

    final messages = await repository.getLatestMessages(
      const SessionRef(id: 42, type: SessionType.group),
    );
    final cached = await repository.getCachedRecentMessages(
      const SessionRef(id: 42, type: SessionType.group),
    );

    expect(messages.single.content, 'cached from network');
    expect(cached.single.msgId, 101);
    expect(cached.single.content, 'cached from network');
  });

  test('getCachedOlderMessages ignores sparse cache pages', () async {
    final database = AppDatabase(NativeDatabase.memory());
    final cache = MessageCacheStore(database);
    addTearDown(cache.close);
    final repository = ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: MockClient((request) async {
          return http.Response('unexpected ${request.url.path}', 404);
        }),
      ),
      messageCache: cache,
    );
    const session = SessionRef(id: 42, type: SessionType.single);
    await cache.upsertMessages(
      accountUserId: 7,
      session: session,
      messages: [
        ChatMessage.fromJson(_messageJson(msgId: 1000, createdTime: 1000)),
        ChatMessage.fromJson(_messageJson(msgId: 1001, createdTime: 1001)),
        ChatMessage.fromJson(_messageJson(msgId: 100, createdTime: 100)),
      ],
    );

    final page = await repository.getCachedOlderMessages(
      session,
      beforeMsgId: 1000,
      count: 50,
    );
    final fallback = await repository.getAvailableCachedOlderMessages(
      session,
      beforeMsgId: 1000,
      count: 50,
    );

    expect(page.messages, isEmpty);
    expect(page.reachedHistoryStart, isFalse);
    expect(fallback.messages.map((message) => message.msgId), [100]);
    expect(fallback.reachedHistoryStart, isTrue);
  });

  test(
    'forwardMessages uses single forward endpoint and caches local message',
    () async {
      late Map<String, Object?> capturedBody;

      final client = MockClient((request) async {
        if (request.url.path == '/api/v2/users/7/forward/single') {
          capturedBody = jsonDecode(request.body) as Map<String, Object?>;
          return _jsonResponse({'responses': []});
        }
        return http.Response('unexpected ${request.url.path}', 404);
      });
      final database = AppDatabase(NativeDatabase.memory());
      final cache = MessageCacheStore(database);
      addTearDown(cache.close);
      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
        messageCache: cache,
        now: () => DateTime.fromMillisecondsSinceEpoch(1777868613656),
      );
      final source = ChatMessage(
        fromId: 3,
        sessionId: 3,
        toId: 7,
        sessionType: SessionType.single,
        token: 'source-token',
        msgId: 10,
        kind: MessageKind.singleText,
        typeName: MessageKind.singleText.wireName,
        content: 'forward me',
        createdTime: 1777868600000,
        status: 'OK',
        extend: '',
        sendTime: 1777868600000,
        flag: 0,
        read: true,
      );
      const target = ChatThread(
        session: SessionRef(id: 42, type: SessionType.group),
        title: 'Class Group',
        subtitle: 'CLASS',
        avatarUrl: '',
        membersCount: 12,
      );

      final sent = await repository.forwardMessages([source], [target]);
      final requestMessage = capturedBody['messages']! as Map<String, Object?>;
      final requestSessions = capturedBody['sessions']! as List<Object?>;
      final requestTarget = requestSessions.single! as Map<String, Object?>;
      final token = requestTarget['token']! as String;
      final cached = await repository.getCachedRecentMessages(target.session);

      expect(requestMessage['msgType'], 'SINGLE_TEXT');
      expect(requestMessage['msgContent'], 'forward me');
      expect(requestTarget['sessionType'], 'GROUP');
      expect(requestTarget['sessionId'], '42');
      expect(token, isNotEmpty);
      expect(sent.single.session, target.session);
      expect(sent.single.typeName, 'GROUP_TEXT');
      expect(sent.single.token, token);
      expect(sent.single.content, 'forward me');
      expect(cached.single.token, token);
      expect(cached.single.typeName, 'GROUP_TEXT');
    },
  );

  test('createChatGroup includes current user and XY tags', () async {
    late Map<String, Object?> capturedBody;

    final client = MockClient((request) async {
      capturedBody = jsonDecode(request.body) as Map<String, Object?>;
      return _jsonResponse({
        'id': 99,
        'name': capturedBody['name'],
        'avatar': '',
        'creator': 7,
        'createAt': 1777868613656,
        'tags': capturedBody['tags'],
      });
    });

    final repository = ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
    );

    final result = await repository.createChatGroup(
      name: 'Study Group',
      memberIds: [3, 4],
    );

    expect(capturedBody['type'], chatGroupMenuType);
    expect(capturedBody['creator'], 7);
    expect(capturedBody['members'], [7, 3, 4]);
    expect(capturedBody['tags'], [
      {'key': groupTypeTagKey, 'value': '$defaultCreateGroupType'},
    ]);
    expect(result.id, 99);
  });

  test(
    'cacheAllMessageMetadata pages by newest-to-oldest response cursor',
    () async {
      final capturedQueries = <Map<String, String>>[];
      final progresses = <FullMessageCacheProgress>[];
      final client = MockClient((request) async {
        capturedQueries.add(request.url.queryParameters);
        final begin = request.url.queryParameters['msgIdBegin'];
        final count = request.url.queryParameters['msgCount'];
        expect(request.url.path, '/api/v1/users/7/sessions/42/messages');
        expect(count, '3');
        return _jsonResponse(
          begin == '-1'
              ? [
                  _messageJson(msgId: 5576, createdTime: 1780663298463),
                  _messageJson(msgId: 5575, createdTime: 1780469560204),
                  _messageJson(msgId: 5574, createdTime: 1779757314707),
                ]
              : [
                  _messageJson(msgId: 5573, createdTime: 1779757302193),
                  _messageJson(msgId: 5572, createdTime: 1779671556664),
                ],
        );
      });
      final database = AppDatabase(NativeDatabase.memory());
      final cache = MessageCacheStore(database);
      addTearDown(cache.close);
      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
        messageCache: cache,
      );

      final result = await repository.cacheAllMessageMetadata(
        threads: const [
          ChatThread(
            session: SessionRef(id: 42, type: SessionType.single),
            title: 'Images',
            subtitle: 'Single',
            avatarUrl: '',
            membersCount: 1,
          ),
        ],
        options: const FullMessageCacheOptions(
          pageSize: 3,
          requestDelay: Duration.zero,
        ),
        onProgress: progresses.add,
      );
      final cached = await repository.getCachedRecentMessages(
        const SessionRef(id: 42, type: SessionType.single),
        count: 10,
      );
      final stats = await repository.getMessageCacheStats(
        currentSession: const SessionRef(id: 42, type: SessionType.single),
      );

      expect(result.cancelled, isFalse);
      expect(result.completedSessions, 1);
      expect(result.totalMessages, 5);
      expect(capturedQueries.map((query) => query['msgIdBegin']), [
        '-1',
        '5574',
      ]);
      expect(cached.map((message) => message.msgId), [
        5572,
        5573,
        5574,
        5575,
        5576,
      ]);
      expect(cached.last.payload.url, contains('5576.jpg'));
      expect(progresses.last.phase, FullMessageCachePhase.completed);
      expect(stats.totalMessages, 5);
      expect(stats.fullyCachedSessions, 1);
      expect(stats.currentSessionFullyCached, isTrue);
    },
  );

  test('cacheAllMessageMetadata clamps request size to 900', () async {
    late String capturedCount;
    final client = MockClient((request) async {
      capturedCount = request.url.queryParameters['msgCount']!;
      return _jsonResponse(const []);
    });
    final database = AppDatabase(NativeDatabase.memory());
    final cache = MessageCacheStore(database);
    addTearDown(cache.close);
    final repository = ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
      messageCache: cache,
    );

    await repository.cacheAllMessageMetadata(
      threads: const [
        ChatThread(
          session: SessionRef(id: 42, type: SessionType.single),
          title: 'Images',
          subtitle: 'Single',
          avatarUrl: '',
          membersCount: 1,
        ),
      ],
      options: const FullMessageCacheOptions(
        pageSize: 1200,
        requestDelay: Duration.zero,
      ),
    );

    expect(capturedCount, '900');
  });

  test(
    'cacheAllMessageMetadata supports cancellation between sessions',
    () async {
      final token = FullMessageCacheCancelToken();
      final requestedSessions = <String>[];
      final client = MockClient((request) async {
        requestedSessions.add(request.url.path);
        return _jsonResponse([_messageJson(msgId: 10, createdTime: 100)]);
      });
      final database = AppDatabase(NativeDatabase.memory());
      final cache = MessageCacheStore(database);
      addTearDown(cache.close);
      final repository = ChatRepository(
        XYApiClient(
          session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
          httpClient: client,
        ),
        messageCache: cache,
      );

      final result = await repository.cacheAllMessageMetadata(
        threads: const [
          ChatThread(
            session: SessionRef(id: 42, type: SessionType.single),
            title: 'One',
            subtitle: '',
            avatarUrl: '',
            membersCount: 1,
          ),
          ChatThread(
            session: SessionRef(id: 43, type: SessionType.single),
            title: 'Two',
            subtitle: '',
            avatarUrl: '',
            membersCount: 1,
          ),
        ],
        options: const FullMessageCacheOptions(requestDelay: Duration.zero),
        cancelToken: token,
        onProgress: (progress) {
          if (progress.currentSessionMessages > 0) token.cancel();
        },
      );

      expect(result.cancelled, isTrue);
      expect(result.completedSessions, 0);
      expect(result.totalMessages, 1);
      expect(requestedSessions, ['/api/v1/users/7/sessions/42/messages']);
    },
  );
}

http.Response _jsonResponse(Object value) {
  return http.Response(jsonEncode(value), 200);
}

StreamedResponse _streamedJsonResponse(Object value) {
  return StreamedResponse(Stream.value(utf8.encode(jsonEncode(value))), 200);
}

Map<String, Object?> _messageJson({
  required int msgId,
  required int createdTime,
}) {
  return {
    'fromId': 7,
    'sessionId': 42,
    'toId': 42,
    'sessionType': 'SINGLE',
    'token': 'token-$msgId',
    'msgId': msgId,
    'type': 'SINGLE_IMAGE',
    'content': jsonEncode({
      'img_height': 1440,
      'img_width': 1080,
      'localimg_url': '/storage/emulated/0/DCIM/$msgId.jpg',
      'serverimg_url': 'https://files.example.test/$msgId.jpg',
      'filePath': '',
      'msgIds': '',
      'success': true,
    }),
    'createdTime': createdTime,
    'status': 'OK',
    'extend': '',
    'sendTime': 0,
    'flag': 0,
    'read': false,
  };
}

Map<String, Object?> _noteHistory({required int noteId, required String url}) {
  return {
    'noteId': noteId,
    'url': url,
    'imageUrl': 'https://files.example.test/note.png',
    'extend': '{}',
    'version': 1777868613656 + noteId,
    'createTime': 1777868613656 + noteId,
    'creator': 7,
    'sourceId': 0,
    'aiChatId': 0,
  };
}

String _xyStroke(int x1, int y1, int x2, int y2) {
  return '240,320,20,30&1.0@4.0@1.5=0#-16777216#'
      '$x1,$y1,0.5;$x2,$y2,0.5#$x1,$y1,$x2,$y2#4.0';
}

Map<String, Object?> _contactsResponse({bool includeTeacher = true}) {
  return {
    'selfResponse': {
      'userInfos': [
        {
          'userId': 7,
          'schoolId': 10,
          'schoolName': 'School',
          'roles': ['student'],
          'name': 'Self',
          'sex': 1,
        },
      ],
    },
    'groupResponse': {'groups': []},
    'relationshipResponse': {
      'relationships': [
        {
          'type': 1,
          'groupId': 42,
          'userId': 3,
          'departed': false,
          'subjects': ['math'],
        },
      ],
    },
    'userResponse': {
      'userInfos': includeTeacher
          ? [
              {
                'userId': 3,
                'schoolId': 10,
                'schoolName': 'School',
                'roles': ['teacher'],
                'name': 'Teacher',
                'sex': 2,
              },
            ]
          : [],
    },
  };
}

Map<String, Object?> _groupsResponse() {
  return {
    'groups': [
      {
        'id': 42,
        'type': 'CLASS',
        'name': 'Class Group',
        'creator': 7,
        'tags': [],
        'members': [
          {'userId': 7, 'joinTime': 1, 'leaveTime': 0, 'status': 'OK'},
          {'userId': 3, 'joinTime': 1, 'leaveTime': 0, 'status': 'OK'},
        ],
      },
    ],
  };
}
