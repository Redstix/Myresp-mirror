import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'json_utils.dart';

class UserTokenClient {
  UserTokenClient({
    http.Client? httpClient,
    Uri? endpoint,
    this.timeout = const Duration(seconds: 12),
  }) : endpoint = endpoint ?? defaultEndpoint,
       _httpClient = httpClient ?? http.Client(),
       _ownsClient = httpClient == null;

  static final Uri defaultEndpoint = Uri.parse(
    const String.fromEnvironment(
      'MY_RESP_TOKEN_ENDPOINT',
      defaultValue: 'https://YOUR_TOKEN_SERVICE_HOST/api/tk/get',
    ),
  );
  static final RegExp _userIdPattern = RegExp(r'^\d+$');

  final Uri endpoint;
  final Duration timeout;
  final http.Client _httpClient;
  final bool _ownsClient;

  Future<String> fetchJwt(String userId) => fetchJwtByUserId(userId);

  Future<String> fetchJwtByUserId(String userId) async {
    final normalizedUserId = _normalizeUserId(userId);
    return _fetchJwt({'user_id': normalizedUserId});
  }

  Future<String> fetchJwtByAccount(String account) async {
    final normalizedAccount = _normalizeAccount(account);
    return _fetchJwt({'account': normalizedAccount});
  }

  Future<String> _fetchJwt(Map<String, String> queryParameters) async {
    final uri = endpoint.replace(
      queryParameters: {...endpoint.queryParameters, ...queryParameters},
    );

    final http.Response response;
    try {
      response = await _httpClient.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const UserTokenException('Token 服务请求超时');
    } on http.ClientException catch (error) {
      throw UserTokenException('Token 服务请求失败: ${error.message}');
    }

    if (response.statusCode != 200) {
      throw UserTokenException('Token 服务返回 HTTP ${response.statusCode}');
    }

    final json = _decodeObject(response.body);
    final token = asString(json['token']).trim();
    if (token.isNotEmpty) return token;

    final error = asString(json['error']).trim();
    if (error.isNotEmpty) throw UserTokenException(error);

    throw const UserTokenException('Token 服务响应缺少 token');
  }

  void close() {
    if (_ownsClient) _httpClient.close();
  }

  String _normalizeUserId(String value) {
    final userId = value.trim();
    final parsed = int.tryParse(userId);
    if (parsed == null || parsed <= 0 || !_userIdPattern.hasMatch(userId)) {
      throw const UserTokenException('请输入有效 User ID');
    }
    return userId;
  }

  String _normalizeAccount(String value) {
    final account = value.trim();
    if (account.isEmpty) {
      throw const UserTokenException('请输入有效账号名');
    }
    return account;
  }

  Map<String, Object?> _decodeObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) {
        throw const FormatException();
      }
      return asObject(decoded);
    } catch (_) {
      throw const UserTokenException('Token 服务响应格式不正确');
    }
  }
}

class UserTokenException implements Exception {
  const UserTokenException(this.message);

  final String message;

  @override
  String toString() => message;
}
