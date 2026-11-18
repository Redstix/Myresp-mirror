import 'dart:math';

import 'package:flutter/foundation.dart';

class XYHeaders {
  const XYHeaders._();

  static const _userAgent =
      'com.xh.arespunc/v1.91.4.20250715 (SUMSUNG; android; 11; RXXXXXXXXXX)';

  static Map<String, String> common({
    required String jwt,
    int? userId,
    String? contentType = 'application/json; charset=utf-8',
    Map<String, String>? extra,
  }) {
    final headers = <String, String>{
      'Authorization': 'Bearer $jwt',
      'X-B3-SpanId': _randomHex(16),
      'X-B3-TraceId': _randomHex(32),
      'XHCore-Version': '4.1.33',
      'X-Accept-Security': 's/md5v1',
    };

    if (userId != null && userId > 0) {
      headers['UserId'] = userId.toString();
    }

    if (contentType != null) {
      headers['Content-Type'] = contentType;
    }

    if (!kIsWeb) {
      headers['User-Agent'] = _userAgent;
      headers['Connection'] = 'Keep-Alive';
      headers['Accept-Encoding'] = 'gzip';
    }

    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  static String _randomHex(int length) {
    final random = _secureRandom();
    final buffer = StringBuffer();
    while (buffer.length < length) {
      buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString().substring(0, length);
  }

  static Random _secureRandom() {
    try {
      return Random.secure();
    } catch (_) {
      return Random();
    }
  }
}
