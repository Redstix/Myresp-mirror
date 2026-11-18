import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/full_message_cache.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/xy_api_client.dart';
import 'package:my_resp/state/cache_controller.dart';
import 'package:my_resp/state/conversation_controller.dart' show LoadStatus;

/// 用假宿主隔离验证 CacheController：无仓库时安全降级、空会话集判失败、
/// 进行中拒绝清理、reset 清零状态且不触发通知。
void main() {
  ChatRepository repositoryThatRejectsHttp() {
    final client = MockClient((request) async {
      fail('unexpected HTTP call to ${request.url}');
    });
    return ChatRepository(
      XYApiClient(
        session: const AuthSession(jwt: 'jwt-token', userId: 7, claims: {}),
        httpClient: client,
      ),
    );
  }

  test('getLocalCacheStats returns zero stats without a repository', () async {
    final controller = CacheController(host: _FakeCacheHost());
    addTearDown(controller.dispose);

    final stats = await controller.getLocalCacheStats();

    expect(stats.totalMessages, 0);
    expect(stats.cachedSessions, 0);
  });

  test('cacheAllMessageMetadata fails when there are no threads', () async {
    final host = _FakeCacheHost()..repository = repositoryThatRejectsHttp();
    final controller = CacheController(host: host);
    addTearDown(controller.dispose);

    final ok = await controller.cacheAllMessageMetadata();

    expect(ok, isFalse);
    expect(controller.fullMessageCacheStatus, LoadStatus.failed);
    expect(controller.fullMessageCacheError, '没有可缓存的会话');
  });

  test('clearLocalCaches refuses while a full cache run is active', () async {
    final host = _FakeCacheHost()..repository = repositoryThatRejectsHttp();
    final controller = CacheController(host: host);
    addTearDown(controller.dispose);
    controller.fullMessageCacheStatus = LoadStatus.loading;

    expect(controller.isFullMessageCacheRunning, isTrue);
    await expectLater(controller.clearLocalCaches(), throwsStateError);
    expect(host.clearConversationCalls, 0);
  });

  test('reset clears state without notifying', () {
    final controller = CacheController(host: _FakeCacheHost());
    addTearDown(controller.dispose);
    controller.fullMessageCacheStatus = LoadStatus.loading;
    controller.fullMessageCacheError = 'boom';
    controller.fullMessageCacheProgress = const FullMessageCacheProgress(
      phase: FullMessageCachePhase.running,
      totalSessions: 3,
      completedSessions: 1,
      totalMessages: 10,
    );
    var notifications = 0;
    controller.addListener(() => notifications += 1);

    controller.reset();

    expect(controller.fullMessageCacheStatus, LoadStatus.idle);
    expect(controller.fullMessageCacheError, isNull);
    expect(controller.fullMessageCacheProgress.phase, FullMessageCachePhase.idle);
    expect(notifications, 0);
  });
}

class _FakeCacheHost implements CacheHost {
  @override
  ChatRepository? repository;
  @override
  ChatThread? selectedThread;
  @override
  List<ChatThread> threads = const [];

  int clearConversationCalls = 0;

  @override
  void clearConversationMessages() {
    clearConversationCalls += 1;
  }
}
