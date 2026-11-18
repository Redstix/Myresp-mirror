import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/xy_signer.dart';
import 'dart:convert';

void main() {
  test('signs GET without body', () {
    final uri = Uri.parse('https://example.test/api?a=1');

    final signed = XYSigner.signUri(
      method: 'GET',
      uri: uri,
      jwt: 'token',
      key: 'key',
      nowMillis: 1000,
    );

    final source = 'GET${uri}1000keyAuthorization: Bearer token';
    expect(signed.queryParameters['t'], '1000');
    expect(
      signed.queryParameters['sign'],
      md5.convert(utf8.encode(source)).toString(),
    );
  });

  test('signs POST with small body', () {
    final uri = Uri.parse('https://example.test/api');
    const body = '{"all":true}';

    final source = XYSigner.buildSource(
      method: 'POST',
      uri: uri,
      timestamp: 2000,
      jwt: 'token',
      key: 'key',
      body: body,
    );

    expect(source, 'POST${uri}2000key${body}Authorization: Bearer token');
  });

  test('does not include DELETE body', () {
    final uri = Uri.parse('https://example.test/api');

    final source = XYSigner.buildSource(
      method: 'DELETE',
      uri: uri,
      timestamp: 2000,
      jwt: 'token',
      key: 'key',
      body: '{"ignored":true}',
    );

    expect(source, 'DELETE${uri}2000keyAuthorization: Bearer token');
  });
}
