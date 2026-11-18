import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_resp/data/user_token_client.dart';

void main() {
  test('fetches jwt by user id from token service', () async {
    late Uri capturedUri;
    final client = UserTokenClient(
      endpoint: Uri.parse('https://token.example.test/api/tk/get'),
      httpClient: MockClient((request) async {
        capturedUri = request.url;
        return _jsonResponse({'token': 'jwt-token'});
      }),
    );

    final token = await client.fetchJwt('123456');

    expect(token, 'jwt-token');
    expect(capturedUri.path, '/api/tk/get');
    expect(capturedUri.queryParameters['user_id'], '123456');
  });

  test('fetches jwt by account from token service', () async {
    late Uri capturedUri;
    final client = UserTokenClient(
      endpoint: Uri.parse('https://token.example.test/api/tk/get'),
      httpClient: MockClient((request) async {
        capturedUri = request.url;
        return _jsonResponse({'account': 'myaccount', 'token': 'jwt-token'});
      }),
    );

    final token = await client.fetchJwtByAccount(' myaccount ');

    expect(token, 'jwt-token');
    expect(capturedUri.path, '/api/tk/get');
    expect(capturedUri.queryParameters['account'], 'myaccount');
    expect(capturedUri.queryParameters.containsKey('user_id'), isFalse);
  });

  test('rejects empty account before requesting token service', () async {
    var requested = false;
    final client = UserTokenClient(
      endpoint: Uri.parse('https://token.example.test/api/tk/get'),
      httpClient: MockClient((request) async {
        requested = true;
        return http.Response('{}', 200);
      }),
    );

    expect(
      () => client.fetchJwtByAccount('   '),
      throwsA(isA<UserTokenException>()),
    );
    expect(requested, isFalse);
  });

  test('surfaces token service error message', () async {
    final client = UserTokenClient(
      endpoint: Uri.parse('https://token.example.test/api/tk/get'),
      httpClient: MockClient((request) async {
        return _jsonResponse({'error': '用户未保存 token'});
      }),
    );

    expect(
      () => client.fetchJwt('123456'),
      throwsA(
        isA<UserTokenException>().having(
          (error) => error.message,
          'message',
          '用户未保存 token',
        ),
      ),
    );
  });

  test('rejects invalid user id before requesting token service', () async {
    var requested = false;
    final client = UserTokenClient(
      endpoint: Uri.parse('https://token.example.test/api/tk/get'),
      httpClient: MockClient((request) async {
        requested = true;
        return http.Response('{}', 200);
      }),
    );

    expect(() => client.fetchJwt('abc'), throwsA(isA<UserTokenException>()));
    expect(requested, isFalse);
  });
}

http.Response _jsonResponse(Map<String, Object?> body) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}
