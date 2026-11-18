import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/models.dart';

void main() {
  test('parses contacts response', () {
    final contacts = ContactsResponse.fromJson({
      'selfResponse': {
        'userInfos': [
          {
            'userId': 1,
            'schoolId': 10,
            'schoolName': 'School',
            'roles': ['student'],
            'name': 'Self',
            'sex': 1,
          },
        ],
      },
      'groupResponse': {
        'groups': [
          {
            'type': 1,
            'groupId': 2,
            'name': 'Class',
            'abbr': 'C',
            'departed': false,
            'schoolId': 10,
            'schoolName': 'School',
          },
        ],
      },
      'relationshipResponse': {
        'relationships': [
          {
            'type': 1,
            'groupId': 2,
            'userId': 3,
            'departed': false,
            'subjects': ['math'],
          },
        ],
      },
      'userResponse': {
        'userInfos': [
          {
            'userId': 3,
            'schoolId': 10,
            'schoolName': 'School',
            'roles': ['teacher'],
            'name': 'Teacher',
            'sex': 2,
          },
        ],
      },
    });

    expect(contacts.self?.displayName, 'Self');
    expect(contacts.categories.single.name, 'Class');
    expect(contacts.relationships.single.userId, 3);
    expect(contacts.users.single.roles, ['teacher']);
  });

  test('parses unknown message type without failing', () {
    final message = ChatMessage.fromJson({
      'fromId': 1,
      'sessionId': 2,
      'toId': 3,
      'sessionType': 'GROUP',
      'token': 'abc',
      'msgId': 4,
      'type': 'CUSTOM',
      'content': 'hello',
      'createdTime': 5,
      'status': 'SENT',
      'extend': '',
      'sendTime': 6,
      'flag': 0,
      'read': true,
    });

    expect(message.kind, MessageKind.unknown);
    expect(message.typeName, 'CUSTOM');
    expect(message.sessionType, SessionType.group);
  });

  test('parses and marks revoked chat message status', () {
    final message = ChatMessage.fromJson({
      'fromId': 7,
      'sessionId': 42,
      'toId': 42,
      'sessionType': 'GROUP',
      'token': 'abc',
      'msgId': 4,
      'type': 'GROUP_TEXT',
      'content': 'hello',
      'createdTime': 5,
      'status': 'REVOKE,1777868613656',
      'statusOperator': '7',
      'extend': '',
      'sendTime': 6,
      'flag': 0,
      'read': true,
    });

    expect(message.isRevoked, isTrue);
    expect(message.statusOperator, '7');
    expect(message.toJson()['statusOperator'], '7');
  });

  test('revokedBy follows XY local status format for text messages', () {
    final message = ChatMessage.fromJson({
      'fromId': 7,
      'sessionId': 42,
      'toId': 42,
      'sessionType': 'GROUP',
      'token': 'abc',
      'msgId': 4,
      'type': 'GROUP_TEXT',
      'content': 'hello',
      'createdTime': 5,
      'status': 'OK',
      'extend': '',
      'sendTime': 6,
      'flag': 0,
      'read': true,
    });

    final revoked = message.revokedBy(
      7,
      now: DateTime.fromMillisecondsSinceEpoch(1777868613656),
    );

    expect(revoked.status, 'REVOKE,1777868613656');
    expect(revoked.statusOperator, '7');
    expect(revoked.isRevoked, isTrue);
  });

  test('builds group text send request', () {
    final request = ChatMessageSendRequest.text(
      session: const SessionRef(id: 42, type: SessionType.group),
      content: 'hello',
      token: 'token-1',
      createTime: 123456,
    );

    expect(request.toJson(), {
      'createTime': 123456,
      'msgContent': 'hello',
      'msgId': 0,
      'msgType': 'GROUP_TEXT',
      'resourceId': '',
      'retry': false,
      'sessionType': 1,
      'token': 'token-1',
    });
  });

  test('builds single text send request', () {
    final request = ChatMessageSendRequest.text(
      session: const SessionRef(id: 42, type: SessionType.single),
      content: 'hello',
      token: 'token-1',
      createTime: 123456,
    );

    expect(request.toJson()['msgType'], 'SINGLE_TEXT');
    expect(request.toJson()['sessionType'], 0);
  });

  test('builds text send request with quote bean json', () {
    final quote = const ChatMessageQuote(
      msgId: 9,
      type: 'GROUP_TEXT',
      fromId: '3',
      content: 'original',
    ).encode();
    final request = ChatMessageSendRequest.text(
      session: const SessionRef(id: 42, type: SessionType.group),
      content: 'reply',
      token: 'token-1',
      createTime: 123456,
      quote: quote,
    );

    final body = request.toJson();
    expect(body['quote'], quote);
    expect(jsonDecode(body['quote']! as String), {
      'msgId': 9,
      'type': 'GROUP_TEXT',
      'fromId': '3',
      'content': 'original',
    });
  });

  test('builds group image send request', () {
    final request = ChatMessageSendRequest.image(
      session: const SessionRef(id: 42, type: SessionType.group),
      serverUrl: 'https://files.example.test/a.png',
      width: 640,
      height: 480,
      token: 'token-1',
      createTime: 123456,
    );
    final body = request.toJson();
    final content = jsonDecode(body['msgContent']! as String);

    expect(body['createTime'], 123456);
    expect(body['msgType'], 'GROUP_IMAGE');
    expect(body['resourceId'], '');
    expect(body['sessionType'], 1);
    expect(content, {
      'localimg_url': '',
      'serverimg_url': 'https://files.example.test/a.png',
      'img_width': 640,
      'img_height': 480,
      'success': true,
      'filePath': '',
      'msgIds': '',
    });
  });

  test('builds single image send request', () {
    final request = ChatMessageSendRequest.image(
      session: const SessionRef(id: 42, type: SessionType.single),
      serverUrl: 'https://files.example.test/a.png',
      width: 640,
      height: 480,
      token: 'token-1',
      createTime: 123456,
    );

    expect(request.toJson()['msgType'], 'SINGLE_IMAGE');
    expect(request.toJson()['sessionType'], 0);
  });

  test('builds group video send request like XY VideoMsgBean', () {
    final request = ChatMessageSendRequest.video(
      session: const SessionRef(id: 42, type: SessionType.group),
      serverUrl: 'https://files.example.test/a.mp4',
      fileSize: 4096,
      token: 'token-1',
      createTime: 123456,
      localUrl: '/tmp/a.mp4',
      thumbPath: '/tmp/a.jpg',
      thumbServerPath: 'https://files.example.test/a.jpg',
    );
    final body = request.toJson();
    final content = jsonDecode(body['msgContent']! as String);

    expect(body['createTime'], 123456);
    expect(body['msgType'], 'GROUP_VIDEO');
    expect(body['resourceId'], '');
    expect(body['sessionType'], 1);
    expect(content, {
      'thumbPath': '/tmp/a.jpg',
      'thumbServerPath': 'https://files.example.test/a.jpg',
      'localUrl': '/tmp/a.mp4',
      'serverUrl': 'https://files.example.test/a.mp4',
      'fileSize': 4096,
      'filePath': '/tmp/a.mp4',
      'msgIds': '',
      'success': true,
    });
  });

  test('builds group note send request like XY NoteMsgBean', () {
    final request = ChatMessageSendRequest.note(
      session: const SessionRef(id: 42, type: SessionType.group),
      serverUrl: 'https://files.example.test/note.png',
      width: 640,
      height: 864,
      noteId: 123,
      token: 'token-1',
      createTime: 123456,
      shared: false,
    );
    final body = request.toJson();
    final content = jsonDecode(body['msgContent']! as String);

    expect(body['createTime'], 123456);
    expect(body['msgType'], 'GROUP_NOTE');
    expect(body['resourceId'], '');
    expect(body['sessionType'], 1);
    expect(content, {
      'localimg_url': '',
      'serverimg_url': 'https://files.example.test/note.png',
      'img_width': 640,
      'img_height': 864,
      'noteId': 123,
      'shared': false,
      'success': true,
      'filePath': '',
      'msgIds': '',
    });
  });

  test('note send request does not inline stroke data into msgContent', () {
    final request = ChatMessageSendRequest.note(
      session: const SessionRef(id: 42, type: SessionType.group),
      serverUrl: 'https://files.example.test/note.png',
      width: 640,
      height: 864,
      noteId: 123,
      token: 'token-1',
      createTime: 123456,
    );

    final body = request.toJson();
    final msgContent = body['msgContent']! as String;
    final content = jsonDecode(msgContent) as Map<String, Object?>;

    expect(content, isNot(contains('strokes')));
    expect(content, isNot(contains('strokesUrl')));
    expect(msgContent.length, lessThan(4096));
    expect(content, isNot(contains('url')));
  });

  test('builds single note send request', () {
    final request = ChatMessageSendRequest.note(
      session: const SessionRef(id: 42, type: SessionType.single),
      serverUrl: 'https://files.example.test/note.png',
      width: 640,
      height: 864,
      noteId: 123,
      token: 'token-1',
      createTime: 123456,
    );

    expect(request.toJson()['msgType'], 'SINGLE_NOTE');
    expect(request.toJson()['sessionType'], 0);
  });

  test('parses active group members like XY relation query', () {
    final group = GroupInfo.fromJson({
      'id': 42,
      'type': 'CLASS',
      'name': 'Class Group',
      'creator': 7,
      'tags': [],
      'members': [
        {'userId': 1, 'joinTime': 1, 'leaveTime': 0, 'status': 'OK'},
        {'userId': 2, 'joinTime': 1, 'leaveTime': 0, 'status': ''},
        {'userId': 3, 'joinTime': 1, 'leaveTime': 0, 'status': '  ok  '},
        {'userId': 4, 'joinTime': 1, 'leaveTime': 2, 'status': 'DELETED'},
      ],
    });

    expect(group.activeMembers.map((member) => member.userId), [1, 2, 3]);
    expect(group.members.last.isActive, isFalse);
  });

  test('parses recent session muteNotifications state', () {
    final recent = RecentSessionInfo.fromJson({
      'sessionId': 42,
      'type': 'GROUP',
      'status': 'OK',
      'updateTime': 100,
      'topSortTime': 200,
      'isTop': 1,
      'muteNotifications': 'OPEN',
      'isPassive': false,
      'isClosed': false,
      'isAssisting': false,
      'latestMsgId': 0,
    });

    expect(recent.pinned, isTrue);
    expect(recent.muted, isTrue);
  });

  test('parses snake_case image message payload json', () {
    final payload = ChatMessagePayload.from(
      kind: MessageKind.groupImage,
      content:
          '{"localimg_url":"/tmp/a.png","serverimg_url":"https://example.test/a.png","img_width":640,"img_height":480}',
    );

    expect(payload.type, ChatMessagePayloadType.image);
    expect(payload.text, '[图片]');
    expect(payload.url, 'https://example.test/a.png');
    expect(payload.width, 640);
    expect(payload.height, 480);
  });

  test('parses note message payload json', () {
    final payload = ChatMessagePayload.from(
      kind: MessageKind.groupNote,
      content: jsonEncode({
        'localimg_url': '',
        'serverimg_url': 'https://files.example.test/note.png',
        'img_width': 640,
        'img_height': 864,
        'noteId': 123,
        'shared': false,
        'success': true,
        'filePath': '',
        'msgIds': '',
        'strokes': '{"strokes":[{"points":[{"x":1,"y":2}]}]}',
        'strokesUrl': 'https://files.example.test/note_strokes.json',
      }),
    );

    expect(payload.type, ChatMessagePayloadType.note);
    expect(payload.text, '[笔记]');
    expect(payload.url, 'https://files.example.test/note.png');
    expect(payload.width, 640);
    expect(payload.height, 864);
    expect(payload.noteId, 123);
    expect(payload.noteShared, isFalse);
    expect(payload.noteStrokesJson, contains('"strokes"'));
    expect(
      payload.noteStrokesUrl,
      'https://files.example.test/note_strokes.json',
    );
  });

  test('parses message quote payload', () {
    final message = ChatMessage.fromJson({
      'fromId': 7,
      'sessionId': 42,
      'toId': 42,
      'sessionType': 'GROUP',
      'token': 'abc',
      'msgId': 4,
      'type': 'GROUP_TEXT',
      'content': 'reply',
      'createdTime': 5,
      'status': 'OK',
      'sendTime': 6,
      'flag': 0,
      'read': true,
      'quote':
          '{"msgId":3,"type":"GROUP_TEXT","fromId":"8","content":"original"}',
    });

    final quote = message.quotedMessage;
    expect(quote?.msgId, 3);
    expect(quote?.type, 'GROUP_TEXT');
    expect(quote?.fromId, '8');
    expect(quote?.payload.text, 'original');
  });

  test('parses camelCase image message payload json for compatibility', () {
    final payload = ChatMessagePayload.from(
      kind: MessageKind.groupImage,
      content:
          '{"localimgUrl":"/tmp/a.png","serverimgUrl":"https://example.test/a.png","imgWidth":640,"imgHeight":480}',
    );

    expect(payload.type, ChatMessagePayloadType.image);
    expect(payload.url, 'https://example.test/a.png');
    expect(payload.width, 640);
    expect(payload.height, 480);
  });

  test('parses voice message payload like XY app', () {
    final payload = ChatMessagePayload.from(
      kind: MessageKind.groupAudio,
      content:
          '{"localpath":"/tmp/a.amr","serverpath":"https://example.test/a.amr","voicelength":12,"hasread":1,"audioText":"hello","showText":true}',
    );

    expect(payload.type, ChatMessagePayloadType.audio);
    expect(payload.text, '[语音] 12”');
    expect(payload.url, 'https://example.test/a.amr');
    expect(payload.audioLengthSeconds, 12);
    expect(payload.hasRead, 1);
    expect(payload.audioText, 'hello');
    expect(payload.showAudioText, isTrue);
  });

  test('parses camelCase voice payload for compatibility', () {
    final payload = ChatMessagePayload.from(
      kind: MessageKind.singleAudio,
      content:
          '{"localPath":"/tmp/a.amr","serverPath":"","duration":7,"hasRead":0}',
    );

    expect(payload.type, ChatMessagePayloadType.audio);
    expect(payload.text, '[语音] 7”');
    expect(payload.url, '/tmp/a.amr');
    expect(payload.audioLengthSeconds, 7);
  });

  test('parses video message payload like XY app', () {
    final payload = ChatMessagePayload.from(
      kind: MessageKind.groupVideo,
      content:
          '{"thumbPath":"/tmp/a.jpg","thumbServerPath":"https://example.test/a.jpg","localUrl":"/tmp/a.mp4","serverUrl":"https://example.test/a.mp4","fileSize":4096}',
    );

    expect(payload.type, ChatMessagePayloadType.video);
    expect(payload.text, '[视频]');
    expect(payload.url, 'https://example.test/a.mp4');
    expect(payload.thumbnailUrl, 'https://example.test/a.jpg');
    expect(payload.fileSizeBytes, 4096);
  });

  test('parses legacy video url fields for compatibility', () {
    final payload = ChatMessagePayload.from(
      kind: MessageKind.singleVideo,
      content:
          '{"videoUrl":"https://example.test/legacy.mp4","coverUrl":"https://example.test/legacy.jpg","videoFileLength":8192}',
    );

    expect(payload.type, ChatMessagePayloadType.video);
    expect(payload.url, 'https://example.test/legacy.mp4');
    expect(payload.thumbnailUrl, 'https://example.test/legacy.jpg');
    expect(payload.fileSizeBytes, 8192);
  });

  test('parses shared file payload json', () {
    final payload = ChatMessagePayload.from(
      kind: MessageKind.groupFile,
      content:
          '{"shareType":"FILE","content":"{\\"fileName\\":\\"report.pdf\\",\\"fileDesc\\":\\"课堂材料\\",\\"businessId\\":\\"file-1\\",\\"suffix\\":\\"pdf\\"}"}',
    );

    expect(payload.type, ChatMessagePayloadType.file);
    expect(payload.text, 'report.pdf');
    expect(payload.fileDescription, '课堂材料');
    expect(payload.businessId, 'file-1');
    expect(payload.suffix, 'pdf');
  });

  test('parses recent sessions with latest message', () {
    final response = RecentSessionsResponse.fromJson({
      'lastTime': 999,
      'sessions': [
        {
          'sessionId': 42,
          'type': 'GROUP',
          'status': 'OK',
          'updateTime': 100,
          'topSortTime': 300,
          'isTop': 1,
          'isPassive': false,
          'isClosed': false,
          'isAssisting': false,
          'latestMsgId': 88,
          'latestMsgType': 'GROUP_TEXT',
          'latestMsgContent': 'last message',
          'latestMsgCreatedDate': 200,
          'latestMsgFromUserId': 7,
          'latestMsgStatus': 'OK',
          'latestMsgExtend': '',
          'latestMsgToken': 'token-88',
          'latestMsgSendTime': 210,
          'latestMsgFlag': 0,
          'latestMsgIsRead': true,
        },
      ],
    });

    final recent = response.sessions.single;
    expect(response.lastTime, 999);
    expect(recent.session, const SessionRef(id: 42, type: SessionType.group));
    expect(recent.pinned, isTrue);
    expect(recent.sortTime, 300);
    expect(recent.latestMessage?.msgId, 88);
    expect(recent.latestMessage?.content, 'last message');
  });

  test('parses unread message sessions', () {
    final response = UnreadMessagesResponse.fromJson({
      'version': 1777868613656,
      'totalCounter': 5,
      'unreadInfoList': [
        {
          'sessionId': 42,
          'sessionType': 'GROUP',
          'unreadCount': 3,
          'latestMsgId': 90,
          'latestMsgType': 'GROUP_TEXT',
          'latestMsgContent': 'unread latest',
          'latestMsgCreatedDate': 300,
          'latestMsgFromUserId': 8,
          'latestMsgStatus': 'OK',
          'latestMsgExtend': '',
          'latestMsgToken': 'token-90',
          'latestMsgFlag': 0,
        },
      ],
    });

    final unread = response.sessions.single;
    expect(response.version, 1777868613656);
    expect(response.totalCounter, 5);
    expect(unread.session, const SessionRef(id: 42, type: SessionType.group));
    expect(unread.unreadCount, 3);
    expect(unread.latestMessage?.msgId, 90);
    expect(unread.latestMessage?.content, 'unread latest');
  });
}
