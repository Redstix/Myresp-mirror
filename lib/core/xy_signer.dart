import 'dart:convert';

import 'package:crypto/crypto.dart';

class XYSigner {
  const XYSigner._();

  static Uri signUri({
    required String method,
    required Uri uri,
    required String jwt,
    required String key,
    String? body,
    int? nowMillis,
  }) {
    final timestamp = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    final source = buildSource(
      method: method,
      uri: uri,
      timestamp: timestamp,
      jwt: jwt,
      key: key,
      body: body,
    );
    final sign = md5.convert(utf8.encode(source)).toString();
    return appendQuery(uri, {'sign': sign, 't': timestamp.toString()});
  }

  static String buildSource({
    required String method,
    required Uri uri,
    required int timestamp,
    required String jwt,
    required String key,
    String? body,
  }) {
    final methodUpper = method.toUpperCase();
    final buffer = StringBuffer()
      ..write(method)
      ..write(uri.toString())
      ..write(timestamp)
      ..write(key);

    final bodyText = body ?? '';
    final bodyBytes = utf8.encode(bodyText);
    if (methodUpper != 'GET' &&
        methodUpper != 'DELETE' &&
        bodyText.isNotEmpty &&
        bodyBytes.length < 1024 * 1024) {
      buffer.write(bodyText);
    }

    if (jwt.isNotEmpty) {
      buffer.write('Authorization: Bearer $jwt');
    }
    return buffer.toString();
  }

  static Uri appendQuery(Uri uri, Map<String, String> values) {
    final query = Map<String, String>.from(uri.queryParameters)..addAll(values);
    return uri.replace(queryParameters: query);
  }
}
