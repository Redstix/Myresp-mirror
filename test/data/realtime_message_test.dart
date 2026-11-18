import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/realtime/realtime_message.dart';

void main() {
  test('parses direct tcp push content', () {
    final session = AuthSession.fromJwt(_jwt({'uid': '7'}));
    final content = jsonEncode({
      'userId': '7',
      'subMsgType': 'direct',
      'payload': jsonEncode({
        'type': 'newMessage',
        'payload': jsonEncode({'peerId': '9', 'msgId': 88}),
      }),
    });

    final event = RealtimeProtocol.parsePushContent(content, session);

    expect(event?.kind, RealtimeEventKind.messageUpdated);
    expect(event?.rawType, 'newMessage');
    expect(event?.session, const SessionRef(id: 9, type: SessionType.single));
  });

  test('parses app-notification service message push content', () {
    final session = AuthSession.fromJwt(_jwt({'uid': '123456'}));
    final businessPayload = {
      'sessionType': 'SERVICE',
      'sessionId': 4,
      'msgId': 151,
      'content': jsonEncode({'style': 3, 'name': '校园通知'}),
    };
    final notificationPayload = {
      'title': '有新消息',
      'content': '您有一条新的服务消息',
      'packageName': 'com.xh.arespunc',
      'payload': jsonEncode({
        'type': 'newServiceMessage',
        'payload': jsonEncode(businessPayload),
      }),
      'screenOn': true,
    };
    final content = jsonEncode({
      'appId': 'zty_stu',
      'clientId': '@RXXXXXXXXXX',
      'payload': jsonEncode(notificationPayload),
      'style': 0,
      'subAppId': 'com.xh.arespunc',
      'subMsgType': 'app-notification',
      'userId': '123456',
    });

    final event = RealtimeProtocol.parsePushContent(content, session);

    expect(event?.kind, RealtimeEventKind.messageUpdated);
    expect(event?.rawType, 'newServiceMessage');
    expect(event?.session, isNull);
  });
}

String _jwt(Map<String, Object?> payload) {
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encoded.signature';
}
