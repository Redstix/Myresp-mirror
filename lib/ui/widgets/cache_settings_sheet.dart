import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/full_message_cache.dart';
import '../../data/local/message_cache_store.dart';
import '../../data/models.dart';
import '../../state/app_controller_provider.dart';
import '../../state/cache_controller.dart';
import '../../state/chat_backup_controller.dart';
import '../../state/controller_providers.dart';
import '../../state/storage_providers.dart';
import '../media/resp_image_cache_manager.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import '../util/confirm_dialog.dart';
import 'app_sheet_scaffold.dart';

Future<void> showCacheSettingsSheet({required BuildContext context}) {
  return showAppSheet<void>(
    context: context,
    builder: (context) {
      return Consumer(
        builder: (context, ref, _) {
          final cache = ref.watch(cacheControllerProvider);
          final backup = ref.watch(chatBackupControllerProvider);
          final bootstrap = ref.watch(bootstrapControllerProvider);
          final coordinator = ref.read(appControllerProvider);
          final auth = ref.read(authControllerProvider);
          return CacheSettingsSheet(
            cache: cache,
            backup: backup,
            accountUserId: coordinator.currentUserId,
            threads: bootstrap.threads,
            selectedThread: coordinator.selectedThread,
            onBackupImported: (userId) async {
              await auth.refreshSavedAccounts();
              if (userId == coordinator.currentUserId) {
                await coordinator.loadBootstrap(cacheFirst: true);
              }
            },
          );
        },
      );
    },
  );
}

class CacheSettingsSheet extends StatefulWidget {
  const CacheSettingsSheet({
    super.key,
    required this.cache,
    required this.threads,
    required this.selectedThread,
    this.backup,
    this.accountUserId = 0,
    this.onBackupImported,
    this.imageStatsLoader,
    this.imageCacheClearer,
  });

  final CacheController cache;
  final ChatBackupController? backup;
  final int accountUserId;
  final List<ChatThread> threads;
  final ChatThread? selectedThread;
  final Future<void> Function(int userId)? onBackupImported;
  final Future<RespImageCacheStats> Function()? imageStatsLoader;
  final Future<void> Function()? imageCacheClearer;

  @override
  State<CacheSettingsSheet> createState() => _CacheSettingsSheetState();
}

class _CacheSettingsSheetState extends State<CacheSettingsSheet> {
  late Future<_CacheStatsSnapshot> _statsFuture = _loadStats();
  _CacheAction? _busyAction;

  @override
  Widget build(BuildContext context) {
    return AppSheetScaffold(
      title: '存储与缓存',
      maxWidth: 520,
      actions: [
        IconButton(
          tooltip: '刷新',
          onPressed: _busyAction == null ? _refreshStats : null,
          icon: const Icon(Icons.refresh),
        ),
      ],
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.cache,
          if (widget.backup != null) widget.backup!,
        ]),
        builder: (context, _) {
          return FutureBuilder<_CacheStatsSnapshot>(
            future: _statsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final stats = snapshot.data ?? _CacheStatsSnapshot.empty;
              return ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  _StatTile(
                    icon: Icons.chat_bubble_outline,
                    title: '聊天记录',
                    value: '${_formatCount(stats.message.totalMessages)} 条消息',
                    subtitle:
                        '${_formatCount(stats.message.cachedSessions)} 个会话可离线查看 · '
                        '${_formatCount(stats.message.fullyCachedSessions)} 个会话已完整保存',
                  ),
                  _StatTile(
                    icon: Icons.forum_outlined,
                    title: '当前会话',
                    value:
                        '${_formatCount(stats.message.currentSessionMessages)} 条消息',
                    subtitle: _currentSessionSubtitle(stats.message),
                  ),
                  _StatTile(
                    icon: Icons.home_outlined,
                    title: '会话列表',
                    value: stats.message.hasHomeSnapshot ? '可离线查看' : '待保存',
                    subtitle: '离线时仍可查看会话、联系人和群组',
                  ),
                  _StatTile(
                    icon: Icons.image_outlined,
                    title: '图片和头像',
                    value: stats.image.totalBytesKnown
                        ? _formatBytes(stats.image.totalBytes)
                        : '${_formatCount(stats.image.objects)} 项',
                    subtitle: '用于加快图片和头像打开速度，可随时清理',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (widget.cache.isFullMessageCacheRunning)
                    _FullMessageCacheProgressTile(
                      progress: widget.cache.fullMessageCacheProgress,
                      onCancel: widget.cache.cancelFullMessageMetadataCache,
                    )
                  else
                    _ActionTile(
                      icon: Icons.archive_outlined,
                      title: '保存全部聊天记录',
                      subtitle: _fullCacheActionSubtitle(),
                      destructive: false,
                      busy: _busyAction == _CacheAction.fullMessageMetadata,
                      enabled: _busyAction == null && widget.threads.isNotEmpty,
                      onTap: _startFullMessageCache,
                    ),
                  if (widget.backup != null) ...[
                    _ActionTile(
                      icon: Icons.file_upload_outlined,
                      title: '导出聊天记录',
                      subtitle: _backupActionSubtitle(
                        fallback: '生成可在“响应”中重新导入的备份文件',
                      ),
                      destructive: false,
                      busy: _busyAction == _CacheAction.exportBackup,
                      enabled:
                          _busyAction == null &&
                          !widget.cache.isFullMessageCacheRunning &&
                          widget.accountUserId > 0 &&
                          (stats.message.totalMessages > 0 ||
                              stats.message.hasHomeSnapshot),
                      onTap: () => _exportBackup(stats.message),
                    ),
                    _ActionTile(
                      icon: Icons.file_download_outlined,
                      title: '导入聊天记录',
                      subtitle: _backupActionSubtitle(
                        fallback: '恢复备份账号，或合并同一账号的本地记录',
                      ),
                      destructive: false,
                      busy: _busyAction == _CacheAction.importBackup,
                      enabled:
                          _busyAction == null &&
                          !widget.cache.isFullMessageCacheRunning,
                      onTap: _importBackup,
                    ),
                  ],
                  _ActionTile(
                    icon: Icons.cleaning_services_outlined,
                    title: '清理当前会话记录',
                    subtitle: '移除此会话已保存的聊天记录',
                    destructive: false,
                    busy: _busyAction == _CacheAction.currentSession,
                    enabled:
                        _busyAction == null &&
                        !widget.cache.isFullMessageCacheRunning &&
                        widget.selectedThread != null &&
                        stats.message.currentSessionMessages > 0,
                    onTap: () => _runAction(
                      _CacheAction.currentSession,
                      widget.cache.clearSelectedThreadCache,
                      '当前会话缓存已清理',
                      confirmTitle: '清理当前会话记录',
                      confirmMessage: '将移除此会话已保存的聊天记录，确定继续吗？',
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.delete_sweep_outlined,
                    title: '清理全部聊天记录',
                    subtitle: '移除此账号已保存的聊天记录和会话列表',
                    destructive: true,
                    busy: _busyAction == _CacheAction.allMessages,
                    enabled:
                        _busyAction == null &&
                        !widget.cache.isFullMessageCacheRunning &&
                        (stats.message.totalMessages > 0 ||
                            stats.message.hasHomeSnapshot),
                    onTap: () => _runAction(
                      _CacheAction.allMessages,
                      widget.cache.clearLocalCaches,
                      '聊天记录缓存已清理',
                      confirmTitle: '清理全部聊天记录',
                      confirmMessage: '将移除此账号已保存的聊天记录和会话列表，确定继续吗？',
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.photo_library_outlined,
                    title: '清理图片和头像',
                    subtitle: '释放已缓存图片占用的存储空间',
                    destructive: true,
                    busy: _busyAction == _CacheAction.images,
                    enabled: _busyAction == null && stats.image.objects > 0,
                    onTap: () => _runAction(
                      _CacheAction.images,
                      _clearImageCache,
                      '图片和头像缓存已清理',
                      confirmTitle: '清理图片和头像',
                      confirmMessage: '将释放已缓存的图片和头像，确定继续吗？',
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<_CacheStatsSnapshot> _loadStats() async {
    final messageStats = await widget.cache.getLocalCacheStats();
    final imageStats =
        await (widget.imageStatsLoader?.call() ??
            RespImageCacheManager.instance.stats());
    return _CacheStatsSnapshot(message: messageStats, image: imageStats);
  }

  void _refreshStats() {
    final statsFuture = _loadStats();
    setState(() {
      _statsFuture = statsFuture;
    });
  }

  Future<void> _runAction(
    _CacheAction action,
    Future<void> Function() run,
    String successMessage, {
    String? confirmTitle,
    String? confirmMessage,
  }) async {
    if (_busyAction != null) return;
    if (confirmMessage != null) {
      final confirmed = await showConfirmDialog(
        context: context,
        title: confirmTitle ?? '确认清理',
        message: confirmMessage,
        confirmLabel: '清理',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
    }
    setState(() => _busyAction = action);
    try {
      await run();
      if (!mounted) return;
      AppFeedback.success(context, successMessage);
      final statsFuture = _loadStats();
      setState(() {
        _statsFuture = statsFuture;
      });
    } catch (error) {
      if (mounted) {
        AppFeedback.error(context, '缓存清理失败: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _busyAction = null);
      }
    }
  }

  Future<void> _startFullMessageCache() async {
    if (_busyAction != null || widget.cache.isFullMessageCacheRunning) {
      return;
    }
    setState(() => _busyAction = _CacheAction.fullMessageMetadata);
    try {
      final completed = await widget.cache.cacheAllMessageMetadata();
      if (!mounted) return;
      final progress = widget.cache.fullMessageCacheProgress;
      if (completed) {
        AppFeedback.success(
          context,
          '已保存 ${_formatCount(progress.totalMessages)} 条聊天记录',
        );
      } else if (progress.phase == FullMessageCachePhase.cancelled) {
        AppFeedback.info(context, '已停止保存聊天记录');
      } else {
        AppFeedback.error(
          context,
          widget.cache.fullMessageCacheError ?? '保存聊天记录失败',
        );
      }
      final statsFuture = _loadStats();
      setState(() {
        _statsFuture = statsFuture;
      });
    } finally {
      if (mounted) {
        setState(() => _busyAction = null);
      }
    }
  }

  Future<void> _exportBackup(MessageCacheStats stats) async {
    final backup = widget.backup;
    if (backup == null || _busyAction != null) return;
    final preparation = await _chooseExportPreparation(stats);
    if (preparation == null || !mounted) return;
    setState(() => _busyAction = _CacheAction.exportBackup);
    try {
      if (preparation == _ExportPreparation.completeFirst) {
        final completed = await widget.cache.cacheAllMessageMetadata();
        if (!mounted) return;
        if (!completed) {
          AppFeedback.error(
            context,
            widget.cache.fullMessageCacheError ?? '补全聊天记录失败，未执行导出',
          );
          return;
        }
      }
      final result = await backup.exportAccount(widget.accountUserId);
      if (!mounted) return;
      if (result == null) {
        AppFeedback.error(context, backup.error ?? '聊天记录导出失败');
      } else if (!result.cancelled) {
        AppFeedback.success(
          context,
          '已导出 ${_formatCount(result.export.manifest.messageCount)} 条聊天记录',
        );
        AppFeedback.info(context, '备份文件未加密，请妥善保管');
      }
    } finally {
      if (mounted) {
        final statsFuture = _loadStats();
        setState(() {
          _busyAction = null;
          _statsFuture = statsFuture;
        });
      }
    }
  }

  Future<_ExportPreparation?> _chooseExportPreparation(
    MessageCacheStats stats,
  ) async {
    final uniqueSessions = widget.threads
        .map((thread) => thread.session.storageKey)
        .toSet()
        .length;
    if (uniqueSessions == 0 || stats.fullyCachedSessions >= uniqueSessions) {
      return _ExportPreparation.currentCache;
    }
    return showDialog<_ExportPreparation>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('部分会话尚未完整保存'),
        content: Text(
          '当前有 ${_formatCount(stats.fullyCachedSessions)}/'
          '${_formatCount(uniqueSessions)} 个会话保存了完整历史。'
          '可以先补全后导出，也可以仅导出当前已有记录。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(_ExportPreparation.currentCache),
            child: const Text('导出当前记录'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(_ExportPreparation.completeFirst),
            child: const Text('先补全再导出'),
          ),
        ],
      ),
    );
  }

  Future<void> _importBackup() async {
    final backup = widget.backup;
    if (backup == null || _busyAction != null) return;
    setState(() => _busyAction = _CacheAction.importBackup);
    try {
      final pending = await backup.pickBackup();
      if (!mounted) return;
      if (pending == null) {
        if (backup.error != null) {
          AppFeedback.error(context, backup.error!);
        }
        return;
      }
      final manifest = pending.inspection.manifest;
      final confirmed = await showConfirmDialog(
        context: context,
        title: '导入 ${manifest.account.title}',
        message:
            '用户ID ${manifest.account.userId} · '
            '${_formatCount(manifest.messageCount)} 条消息\n'
            '导出时间：${_formatBackupTime(manifest.createdDate)}\n'
            '${manifest.isComplete ? '完整历史备份' : '部分历史备份'}\n\n'
            '同一账号的记录会合并，本机已有 JWT 不会被覆盖。',
        confirmLabel: '导入',
      );
      if (!confirmed || !mounted) return;
      final result = await backup.importBackup(pending);
      if (!mounted) return;
      if (result == null) {
        AppFeedback.error(context, backup.error ?? '聊天记录导入失败');
        return;
      }
      await widget.onBackupImported?.call(result.account.userId);
      if (!mounted) return;
      AppFeedback.success(
        context,
        '已恢复 ${_formatCount(result.totalBackupMessages)} 条聊天记录',
      );
    } finally {
      if (mounted) {
        final statsFuture = _loadStats();
        setState(() {
          _busyAction = null;
          _statsFuture = statsFuture;
        });
      }
    }
  }

  Future<void> _clearImageCache() async {
    final imageCacheClearer = widget.imageCacheClearer;
    if (imageCacheClearer != null) {
      await imageCacheClearer();
      return;
    }
    await RespImageCacheManager.instance.emptyCache();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  String _currentSessionSubtitle(MessageCacheStats stats) {
    final selected = widget.selectedThread;
    if (selected == null) return '未选择会话';
    if (stats.currentSessionFullyCached) {
      return '${selected.title} · 已完整保存';
    }
    return selected.title;
  }

  String _fullCacheActionSubtitle() {
    final error = widget.cache.fullMessageCacheError?.trim();
    if (error != null && error.isNotEmpty) return error;
    final progress = widget.cache.fullMessageCacheProgress;
    if (progress.phase == FullMessageCachePhase.completed) {
      return '上次已保存 ${_formatCount(progress.totalMessages)} 条聊天记录';
    }
    if (progress.phase == FullMessageCachePhase.cancelled) {
      return '上次已停止，可重新开始';
    }
    return '补全历史记录，让搜索、日期跳转和后续导出更完整';
  }

  String _backupActionSubtitle({required String fallback}) {
    final backup = widget.backup;
    if (backup == null || !backup.isBusy || backup.progressLabel.isEmpty) {
      return fallback;
    }
    return backup.progressLabel;
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: scheme.secondaryContainer,
        foregroundColor: scheme.onSecondaryContainer,
        child: Icon(icon),
      ),
      title: Text(title),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Text(
        value,
        style: theme.textTheme.titleSmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.destructive,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool destructive;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : scheme.primary;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: enabled,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        foregroundColor: color,
        child: busy
            ? SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              )
            : Icon(icon),
      ),
      title: Text(title),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
      onTap: enabled ? onTap : null,
    );
  }
}

class _FullMessageCacheProgressTile extends StatelessWidget {
  const _FullMessageCacheProgressTile({
    required this.progress,
    required this.onCancel,
  });

  final FullMessageCacheProgress progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sessionText = progress.currentLabel.isEmpty
        ? '准备缓存'
        : progress.currentLabel;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.primaryContainer.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.16)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    child: const Icon(Icons.archive_outlined),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '正在保存聊天记录',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          sessionText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(onPressed: onCancel, child: const Text('取消')),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              LinearProgressIndicator(
                value: progress.sessionFraction,
                minHeight: 4,
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _progressText(progress),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _progressText(FullMessageCacheProgress progress) {
    return '会话 ${progress.completedSessions}/${progress.totalSessions} · '
        '当前 ${_formatCount(progress.currentSessionMessages)} 条 · '
        '累计 ${_formatCount(progress.totalMessages)} 条';
  }
}

class _CacheStatsSnapshot {
  const _CacheStatsSnapshot({required this.message, required this.image});

  static const empty = _CacheStatsSnapshot(
    message: MessageCacheStats(
      totalMessages: 0,
      currentSessionMessages: 0,
      cachedSessions: 0,
    ),
    image: RespImageCacheStats(
      objects: 0,
      totalBytes: 0,
      totalBytesKnown: false,
    ),
  );

  final MessageCacheStats message;
  final RespImageCacheStats image;
}

enum _CacheAction {
  fullMessageMetadata,
  exportBackup,
  importBackup,
  currentSession,
  allMessages,
  images,
}

enum _ExportPreparation { currentCache, completeFirst }

String _formatCount(int value) {
  final text = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i += 1) {
    if (i > 0 && (text.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(text[i]);
  }
  return buffer.toString();
}

String _formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  if (unit == 0) return '${bytes}B';
  return '${value.toStringAsFixed(value >= 10 ? 1 : 2)} ${units[unit]}';
}

String _formatBackupTime(DateTime? value) {
  if (value == null) return '未知';
  String two(int number) => number.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}';
}
