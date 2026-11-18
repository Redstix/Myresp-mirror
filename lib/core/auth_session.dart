import 'dart:convert';

class AuthSession {
  const AuthSession({
    required this.jwt,
    required this.userId,
    required this.claims,
  });

  final String jwt;
  final int userId;
  final Map<String, Object?> claims;

  String get deviceId => switch (claims['did']) {
    final String value => value.trim(),
    final int value => value.toString(),
    _ => '',
  };

  static AuthSession fromJwt(String jwt) {
    final token = jwt.trim();
    final parts = token.split('.');
    if (parts.length != 3) {
      throw const AuthSessionException('JWT 格式不正确');
    }

    final payload = _decodeJwtPayload(parts[1]);
    final uid = payload['uid'];
    final userId = switch (uid) {
      final int value => value,
      final String value => int.tryParse(value),
      _ => null,
    };

    if (userId == null || userId <= 0) {
      throw const AuthSessionException('JWT 中缺少有效 uid');
    }

    return AuthSession(jwt: token, userId: userId, claims: payload);
  }

  static Map<String, Object?> _decodeJwtPayload(String payloadPart) {
    try {
      final normalized = base64Url.normalize(payloadPart);
      final bytes = base64Url.decode(normalized);
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) {
        throw const AuthSessionException('JWT payload 不是对象');
      }
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value as Object?),
      );
    } on AuthSessionException {
      rethrow;
    } catch (_) {
      throw const AuthSessionException('JWT payload 无法解析');
    }
  }
}

class AuthSessionException implements Exception {
  const AuthSessionException(this.message);

  final String message;

  @override
  String toString() => message;
}
