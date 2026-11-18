import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/chat_repository.dart';
import '../data/full_message_cache.dart';
import '../data/local/message_cache_store.dart';
import '../data/models.dart';
import '../data/user_token_client.dart';
import '../core/xy_exception.dart';
import 'conversation_controller.dart' show LoadStatus;

/// [CacheController] 依赖、但仍由 [AppController] 拥有的跨领域能力：
/// 当前仓库、选中会话、可缓存的线程列表，以及清空当前会话消息视图。
abstract interface class CacheHost {
  /// 当前账号的仓库；账号未就绪时为 null。
  ChatRepository? get repository;

  /// 当前选中的会话线程。
  ChatThread? get selectedThread;

  /// 当前线程列表（全量缓存的目标集合）。
  List<ChatThread> get threads;

  /// 清空当前会话的消息视图（清缓存后需要刷新 UI）。
  void clearConversationMessages();
}

/// 本地缓存领域的聚焦控制器：负责全量聊天记录缓存的启动/取消/进度，
/// 以及清理账号级 / 单会话缓存与缓存统计。共享上下文经 [CacheHost] 读取。
class CacheController extends ChangeNotifier {
  CacheController({required CacheHost host}) : _host = host;

  final CacheHost _host;

  LoadStatus fullMessageCacheStatus = LoadStatus.idle;
  String? fullMessageCacheError;
  FullMessageCacheProgress fullMessageCacheProgress =
      const FullMessageCacheProgress.idle();
  FullMessageCacheCancelToken? _fullMessageCacheCancelToken;

  bool get isFullMessageCacheRunning {
    return fullMessageCacheStatus == LoadStatus.loading;
  }

  Future<void> clearLocalCaches() async {
    final repository = _host.repository;
    if (repository == null) return;
    if (isFullMessageCacheRunning) {
      throw StateError('正在缓存全部聊天记录，请先取消或等待完成');
    }
    await repository.clearAccountCache();
    _host.clearConversationMessages();
    notifyListeners();
  }

  Future<void> clearSelectedThreadCache() async {
    final repository = _host.repository;
    final thread = _host.selectedThread;
    if (repository == null || thread == null) return;
    if (isFullMessageCacheRunning) {
      throw StateError('正在缓存全部聊天记录，请先取消或等待完成');
    }
    await repository.clearSessionMessageCache(thread.session);
    _host.clearConversationMessages();
    notifyListeners();
  }

  Future<MessageCacheStats> getLocalCacheStats() async {
    final repository = _host.repository;
    if (repository == null) {
      return const MessageCacheStats(
        totalMessages: 0,
        currentSessionMessages: 0,
        cachedSessions: 0,
      );
    }
    return repository.getMessageCacheStats(
      currentSession: _host.selectedThread?.session,
    );
  }

  Future<bool> cacheAllMessageMetadata({
    FullMessageCacheOptions options = const FullMessageCacheOptions(),
  }) async {
    final repository = _host.repository;
    final targetThreads = _host.threads;
    if (repository == null) return false;
    if (isFullMessageCacheRunning) return false;
    if (targetThreads.isEmpty) {
      fullMessageCacheStatus = LoadStatus.failed;
      fullMessageCacheError = '没有可缓存的会话';
      fullMessageCacheProgress = const FullMessageCacheProgress.idle();
      notifyListeners();
      return false;
    }

    final cancelToken = FullMessageCacheCancelToken();
    _fullMessageCacheCancelToken = cancelToken;
    fullMessageCacheStatus = LoadStatus.loading;
    fullMessageCacheError = null;
    fullMessageCacheProgress = FullMessageCacheProgress(
      phase: FullMessageCachePhase.running,
      totalSessions: targetThreads.length,
      completedSessions: 0,
      totalMessages: 0,
    );
    notifyListeners();

    try {
      final result = await repository.cacheAllMessageMetadata(
        threads: targetThreads,
        options: options,
        cancelToken: cancelToken,
        onProgress: (progress) {
          if (_host.repository != repository ||
              _fullMessageCacheCancelToken != cancelToken) {
            return;
          }
          fullMessageCacheProgress = progress;
          notifyListeners();
        },
      );
      if (_host.repository != repository ||
          _fullMessageCacheCancelToken != cancelToken) {
        return false;
      }
      _fullMessageCacheCancelToken = null;
      fullMessageCacheStatus = LoadStatus.idle;
      fullMessageCacheError = null;
      fullMessageCacheProgress = FullMessageCacheProgress(
        phase: result.cancelled
            ? FullMessageCachePhase.cancelled
            : FullMessageCachePhase.completed,
        totalSessions: result.totalSessions,
        completedSessions: result.completedSessions,
        totalMessages: result.totalMessages,
      );
      notifyListeners();
      return !result.cancelled;
    } catch (error) {
      if (_host.repository == repository &&
          _fullMessageCacheCancelToken == cancelToken) {
        _fullMessageCacheCancelToken = null;
        fullMessageCacheStatus = LoadStatus.failed;
        fullMessageCacheError = _messageFrom(error);
        fullMessageCacheProgress = const FullMessageCacheProgress.idle();
        notifyListeners();
      }
      return false;
    }
  }

  void cancelFullMessageMetadataCache() {
    _fullMessageCacheCancelToken?.cancel();
  }

  /// 仓库被替换（账号切换 / 登出）时重置全量缓存状态。与原
  /// `_resetFullMessageCacheState` 行为一致：取消进行中的任务并清零状态，
  /// **不**触发通知（调用方在替换仓库后会统一 notify）。
  void reset() {
    _fullMessageCacheCancelToken?.cancel();
    _fullMessageCacheCancelToken = null;
    fullMessageCacheStatus = LoadStatus.idle;
    fullMessageCacheError = null;
    fullMessageCacheProgress = const FullMessageCacheProgress.idle();
  }

  String _messageFrom(Object error) {
    if (error is UserTokenException) return error.message;
    if (error is XYApiException) return error.toString();
    return error.toString();
  }
}
