import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/core/xy_exception.dart';
import 'package:my_resp/data/contact_repository.dart';
import 'package:my_resp/data/message_repository.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/xy_api_client.dart';

/// 验证拆分出的聚焦仓库可以脱离 ChatRepository 门面独立构造与工作。
/// （完整的网络/缓存行为由 chat_repository_test.dart 经门面委派覆盖。）
void main() {
  XYApiClient apiThatRejectsHttp() {
    final client = MockClient((request) async {
      fail('unexpected HTTP call to ${request.url}');
    });
    return XYApiClient(
      session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
      httpClient: client,
    );
  }

  test('ContactRepository.createChatGroup folds in the current user', () async {
    final repo = ContactRepository(apiThatRejectsHttp());
    // 仅传入空成员：加入自身后只有 1 人，应在发起请求前被本地校验拦下。
    await expectLater(
      repo.createChatGroup(name: '学习小组', memberIds: const []),
      throwsA(
        isA<XYApiException>().having(
          (error) => error.message,
          'message',
          contains('2 名成员'),
        ),
      ),
    );
  });

  test('MessageRepository.sendTextMessage rejects blank content', () async {
    final repo = MessageRepository(apiThatRejectsHttp());
    await expectLater(
      repo.sendTextMessage(
        const SessionRef(id: 3, type: SessionType.single),
        content: '   ',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });
}
