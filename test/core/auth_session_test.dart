import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/auth_session.dart';

void main() {
  test('parses uid from jwt payload string', () {
    final token = _jwt({
      'uid': '12345',
      'name': 'tester',
      'did': 'RXXXXXXXXXX',
    });

    final session = AuthSession.fromJwt(token);

    expect(session.jwt, token);
    expect(session.userId, 12345);
    expect(session.deviceId, 'RXXXXXXXXXX');
    expect(session.claims['name'], 'tester');
  });

  test('rejects malformed token', () {
    expect(
      () => AuthSession.fromJwt('bad-token'),
      throwsA(isA<AuthSessionException>()),
    );
  });

  test('rejects token without valid uid', () {
    final token = _jwt({'uid': 'not-an-int'});

    expect(
      () => AuthSession.fromJwt(token),
      throwsA(isA<AuthSessionException>()),
    );
  });
}

String _jwt(Map<String, Object?> payload) {
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encoded.signature';
}
