import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/app_logger.dart';
import '../../core/xy_constants.dart';
import '../json_utils.dart';

class MicroServerResolver {
  MicroServerResolver({
    http.Client? httpClient,
    String baseUrl = XYConstants.microServerBaseUrl,
    this.timeout = XYConstants.requestTimeout,
  }) : _httpClient = httpClient ?? http.Client(),
       _baseUrl = baseUrl;

  final http.Client _httpClient;
  final String _baseUrl;
  final Duration timeout;

  Future<List<MicroServerEndpoint>> resolveEndpoints(
    String serverType, {
    int mode = 0,
  }) async {
    final endpoint = Uri.parse(
      '$_baseUrl/api/v1/pub/microServer/',
    ).replace(queryParameters: {'serverTypes': serverType});
    AppLogger.realtime('Resolving micro server $serverType from $endpoint');
    final response = await _httpClient.get(endpoint).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      AppLogger.realtime(
        'Micro server $serverType resolve failed: HTTP ${response.statusCode}',
      );
      throw MicroServerException(
        '微服务地址获取失败: HTTP ${response.statusCode}',
        uri: endpoint,
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final servers =
        asList(
              asObject(decoded)['microServerDtoList'],
              (item) => MicroServerEndpoint.fromJson(asObject(item)),
            )
            .where((item) => item.serverType == serverType && item.mode == mode)
            .toList(growable: false)
          ..sort((a, b) => a.index.compareTo(b.index));
    if (servers.isEmpty) {
      AppLogger.realtime(
        'Micro server $serverType has no active mode=$mode entry',
      );
      throw MicroServerException('微服务响应中缺少 $serverType 地址', uri: endpoint);
    }
    for (final server in servers) {
      AppLogger.realtime(
        'Resolved micro server $serverType endpoint -> '
        '${server.domainOrIp}:${server.port} '
        '(serverId=${server.serverId}, index=${server.index})',
      );
    }
    return List.unmodifiable(servers);
  }

  void close() => _httpClient.close();
}

class MicroServerEndpoint {
  const MicroServerEndpoint({
    required this.domainOrIp,
    required this.port,
    required this.dirLocation,
    required this.serverType,
    required this.mode,
    required this.index,
    required this.serverId,
  });

  final String domainOrIp;
  final int port;
  final String dirLocation;
  final String serverType;
  final int mode;
  final int index;
  final int serverId;

  factory MicroServerEndpoint.fromJson(Map<String, Object?> json) {
    return MicroServerEndpoint(
      domainOrIp: asString(json['domainOrIp']).trim(),
      port: asInt(json['port']),
      dirLocation: asString(json['dirLocation']).trim(),
      serverType: asString(json['serverType']).trim(),
      mode: asInt(json['mode']),
      index: asInt(json['index']),
      serverId: asInt(json['serverId']),
    );
  }

  ({String host, int port}) toTcpEndpoint() {
    if (domainOrIp.isEmpty) {
      throw const MicroServerException('微服务地址为空');
    }
    final parsed = Uri.tryParse(domainOrIp);
    final hasScheme = parsed != null && parsed.hasScheme;
    final host = hasScheme ? parsed.host : domainOrIp;
    final resolvedPort = port > 0 ? port : (hasScheme ? parsed.port : 0);
    if (resolvedPort <= 0) {
      throw const MicroServerException('微服务端口为空');
    }
    return (host: host, port: resolvedPort);
  }
}

class MicroServerException implements Exception {
  const MicroServerException(this.message, {this.uri});

  final String message;
  final Uri? uri;

  @override
  String toString() => uri == null ? message : '$message ($uri)';
}
