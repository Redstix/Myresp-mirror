import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:my_resp/data/chat_backup.dart';
import 'package:my_resp/data/chat_repository.dart';
import 'package:my_resp/data/full_message_cache.dart';
import 'package:my_resp/data/local/message_cache_store.dart';
import 'package:my_resp/data/local/app_database.dart';
import 'package:my_resp/data/local/chat_backup_store.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/session_store.dart';
import 'package:my_resp/state/cache_controller.dart';
import 'package:my_resp/state/chat_backup_controller.dart';
import 'package:my_resp/state/conversation_controller.dart' show LoadStatus;
import 'package:my_resp/ui/media/resp_image_cache_manager.dart';
import 'package:my_resp/ui/widgets/cache_settings_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'clear all message cache refreshes stats without setState error',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final cache = _FakeCacheController();

      await tester.pumpWidget(_TestApp(cache: cache));
      await _pumpUntilFound(tester, find.text('2,400 条消息'));

      expect(find.text('2,400 条消息'), findsOneWidget);

      await tester.tap(find.text('清理全部聊天记录'));
      await _pumpUntilFound(tester, find.text('清理'));
      await tester.tap(find.text('清理'));
      await _pumpUntilFound(tester, find.text('聊天记录缓存已清理'));
      await _pumpUntilFound(tester, find.text('0 条消息'));

      expect(cache.clearAllCalls, 1);
      expect(find.text('聊天记录缓存已清理'), findsOneWidget);
      expect(find.text('0 条消息'), findsWidgets);
    },
  );

  testWidgets('starts full message metadata cache from settings sheet', (
    tester,
  ) async {
    final cache = _FakeCacheController();

    await tester.pumpWidget(_TestApp(cache: cache));
    await _pumpUntilFound(tester, find.text('保存全部聊天记录'));

    await tester.tap(find.text('保存全部聊天记录'));
    await _pumpUntilFound(tester, find.text('已保存 3 条聊天记录'));
    await _pumpUntilFound(tester, find.text('上次已保存 3 条聊天记录'));

    expect(cache.fullCacheCalls, 1);
    expect(find.text('已保存 3 条聊天记录'), findsOneWidget);
    expect(find.text('上次已保存 3 条聊天记录'), findsOneWidget);
  });

  testWidgets('shows running full metadata cache progress and cancel action', (
    tester,
  ) async {
    final cache = _FakeCacheController()..startRunningFullCache();

    await tester.pumpWidget(_TestApp(cache: cache));
    await _pumpUntilFound(tester, find.text('正在保存聊天记录'));

    expect(find.text('Class Group'), findsOneWidget);
    expect(find.textContaining('累计 2,400 条'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pump();

    expect(cache.cancelCalls, 1);
  });

  testWidgets('shows chat backup import and export actions', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final backup = ChatBackupController(
      service: ChatBackupService(
        store: ChatBackupStore(database),
        sessionStore: SessionStore(),
      ),
      picker: () async => null,
      saver: (_, _) async => '/tmp/backup.respbackup',
    );
    addTearDown(backup.dispose);

    await tester.pumpWidget(
      _TestApp(cache: _FakeCacheController(), backup: backup),
    );
    await _pumpUntilFound(tester, find.text('导出聊天记录'));

    expect(find.text('导出聊天记录'), findsOneWidget);
    expect(find.text('导入聊天记录'), findsOneWidget);
  });
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxFrames = 20,
}) async {
  for (var i = 0; i < maxFrames; i += 1) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
}

const _threads = [
  ChatThread(
    session: SessionRef(id: 42, type: SessionType.group),
    title: 'Class Group',
    subtitle: 'CLASS',
    avatarUrl: '',
    membersCount: 30,
  ),
];

class _TestApp extends StatelessWidget {
  const _TestApp({required this.cache, this.backup});

  final _FakeCacheController cache;
  final ChatBackupController? backup;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: CacheSettingsSheet(
          cache: cache,
          backup: backup,
          accountUserId: backup == null ? 0 : 7,
          threads: _threads,
          selectedThread: null,
          imageStatsLoader: () async => const RespImageCacheStats(
            objects: 0,
            totalBytes: 0,
            totalBytesKnown: true,
          ),
        ),
      ),
    );
  }
}

class _FakeCacheController extends CacheController {
  _FakeCacheController() : super(host: _StubCacheHost());

  var clearAllCalls = 0;
  var fullCacheCalls = 0;
  var cancelCalls = 0;
  var _messages = 2400;

  @override
  Future<MessageCacheStats> getLocalCacheStats() async {
    return MessageCacheStats(
      totalMessages: _messages,
      currentSessionMessages: _messages == 0 ? 0 : 120,
      cachedSessions: _messages == 0 ? 0 : 6,
      fullyCachedSessions: _messages == 0 ? 0 : 2,
    );
  }

  @override
  Future<void> clearLocalCaches() async {
    clearAllCalls += 1;
    _messages = 0;
  }

  @override
  Future<bool> cacheAllMessageMetadata({
    FullMessageCacheOptions options = const FullMessageCacheOptions(),
  }) async {
    fullCacheCalls += 1;
    fullMessageCacheStatus = LoadStatus.idle;
    fullMessageCacheError = null;
    fullMessageCacheProgress = const FullMessageCacheProgress(
      phase: FullMessageCachePhase.completed,
      totalSessions: 1,
      completedSessions: 1,
      totalMessages: 3,
    );
    notifyListeners();
    return true;
  }

  @override
  void cancelFullMessageMetadataCache() {
    cancelCalls += 1;
  }

  void startRunningFullCache() {
    fullMessageCacheStatus = LoadStatus.loading;
    fullMessageCacheProgress = const FullMessageCacheProgress(
      phase: FullMessageCachePhase.running,
      totalSessions: 6,
      completedSessions: 2,
      totalMessages: 2400,
      currentSession: SessionRef(id: 42, type: SessionType.group),
      currentTitle: 'Class Group',
      currentSessionMessages: 120,
      lastPageMessages: 50,
    );
  }
}

class _StubCacheHost implements CacheHost {
  @override
  ChatRepository? get repository => null;

  @override
  ChatThread? get selectedThread => null;

  @override
  List<ChatThread> get threads => const [];

  @override
  void clearConversationMessages() {}
}
