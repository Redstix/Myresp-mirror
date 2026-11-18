import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_resp/data/realtime/micro_server_resolver.dart';

void main() {
  test('resolves tcp endpoint from active push micro server entry', () async {
    late Uri capturedUri;
    final resolver = MicroServerResolver(
      baseUrl: 'http://ms.example.test',
      httpClient: MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'serverType': 'SA106003,SB107001',
            'updateTime': 1702524647,
            'microServerDtoList': [
              {
                'serverId': 200665,
                'domainOrIp': 'ztp.yunzuoye.net',
                'port': 0,
                'dirLocation': 'ztp',
                'serverType': 'SA106003',
                'mode': 1,
                'index': 1,
              },
              {
                'serverId': 200879,
                'domainOrIp': '47.99.85.219',
                'port': 3200,
                'dirLocation': '',
                'serverType': 'SB107001',
                'mode': 0,
                'index': 2,
              },
            ],
          }),
          200,
        );
      }),
    );

    final endpoints = await resolver.resolveEndpoints('SB107001');

    expect(capturedUri.path, '/api/v1/pub/microServer/');
    expect(capturedUri.queryParameters['serverTypes'], 'SB107001');
    expect(endpoints.single.toTcpEndpoint(), (
      host: '47.99.85.219',
      port: 3200,
    ));
    resolver.close();
  });

  test('ignores closed micro server entries', () async {
    final resolver = MicroServerResolver(
      baseUrl: 'http://ms.example.test',
      httpClient: MockClient((request) async {
        return http.Response(
          jsonEncode({
            'serverType': 'SB107001',
            'microServerDtoList': [
              {
                'serverId': 1,
                'domainOrIp': 'closed.example.test',
                'port': 3200,
                'dirLocation': '',
                'serverType': 'SB107001',
                'mode': 1,
                'index': 1,
              },
            ],
          }),
          200,
        );
      }),
    );

    expect(
      () => resolver.resolveEndpoints('SB107001'),
      throwsA(isA<MicroServerException>()),
    );
    resolver.close();
  });

  test('resolves tcp endpoint from explicit scheme response', () {
    const endpoint = MicroServerEndpoint(
      domainOrIp: 'tcp://push.example.test',
      port: 3200,
      dirLocation: '',
      serverType: 'SB107001',
      mode: 0,
      index: 1,
      serverId: 1,
    );

    expect(endpoint.toTcpEndpoint(), (host: 'push.example.test', port: 3200));
  });
}
