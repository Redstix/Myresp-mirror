import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../state/conversation_controller.dart';
import '../theme/app_dimens.dart';
import 'chat_avatar.dart';
import 'message_type_filter.dart';

class ChatDetailHeader extends StatelessWidget {
  const ChatDetailHeader({
    super.key,
    required this.thread,
    required this.controller,
    required this.onOpenInfo,
    this.onBack,
    this.onSearch,
  });

  final ChatThread thread;
  final ConversationController controller;
  final VoidCallback onOpenInfo;
  final VoidCallback? onBack;
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = controller.conversationStatus;
    return Material(
      color: scheme.surface,
      elevation: 0,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                onBack == null ? AppSpacing.lg : AppSpacing.xs,
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  if (onBack != null) ...[
                    IconButton(
                      tooltip: '返回会话列表',
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                  ],
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      onTap: onOpenInfo,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          children: [
                            ChatAvatar(
                              title: thread.title,
                              avatarUrl: thread.avatarUrl,
                              isGroup: thread.isGroup,
                              size: AppLayout.avatarLg,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    thread.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Row(
                                    children: [
                                      Icon(
                                        thread.isGroup
                                            ? Icons.groups_2_outlined
                                            : Icons.person_outline,
                                        size: AppIconSize.xs,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: Text(
                                          _subtitle(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '聊天详情',
                    onPressed: onOpenInfo,
                    icon: Icon(
                      thread.isGroup
                          ? Icons.group_outlined
                          : Icons.info_outline,
                    ),
                  ),
                  if (thread.pinned || thread.muted)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (thread.pinned)
                            Icon(
                              Icons.push_pin,
                              size: 16,
                              color: scheme.onSurfaceVariant,
                            ),
                          if (thread.muted)
                            Icon(
                              Icons.notifications_off,
                              size: 16,
                              color: scheme.onSurfaceVariant,
                            ),
                        ],
                      ),
                    ),
                  if (status.messagesStatus == LoadStatus.refreshing)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      child: SizedBox.square(
                        dimension: AppIconSize.sm,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  IconButton(
                    tooltip: '搜索聊天记录',
                    onPressed: onSearch,
                    icon: const Icon(Icons.search),
                  ),
                  IconButton(
                    tooltip: '刷新',
                    onPressed: status.messagesStatus == LoadStatus.refreshing
                        ? null
                        : controller.loadLatestMessages,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 0.5),
        ],
      ),
    );
  }

  String _subtitle() {
    if (thread.isGroup) {
      final count = thread.membersCount <= 0
          ? ''
          : '${thread.membersCount} 位成员 · ';
      return '$count${thread.subtitle.isEmpty ? '群聊' : thread.subtitle}';
    }
    return thread.subtitle.isEmpty ? '单聊' : thread.subtitle;
  }
}

class ChatSearchBar extends StatelessWidget {
  const ChatSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.resultCount,
    required this.activeIndex,
    required this.onPrevious,
    required this.onNext,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final int resultCount;
  final int activeIndex;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                minLines: 1,
                maxLines: 1,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: '搜索当前聊天',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, _) {
                      if (value.text.isEmpty) return const SizedBox.shrink();
                      return IconButton(
                        tooltip: '清空',
                        onPressed: controller.clear,
                        icon: const Icon(Icons.close, size: 18),
                      );
                    },
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 11,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              width: 58,
              child: Text(
                _resultLabel(),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: '上一个',
              onPressed: onPrevious,
              icon: const Icon(Icons.keyboard_arrow_up),
            ),
            IconButton(
              tooltip: '下一个',
              onPressed: onNext,
              icon: const Icon(Icons.keyboard_arrow_down),
            ),
            IconButton(
              tooltip: '关闭搜索',
              onPressed: onClose,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }

  String _resultLabel() {
    if (resultCount <= 0 || activeIndex < 0) return '0/0';
    return '${activeIndex + 1}/$resultCount';
  }
}

class ChatMessageTypeFilterBar extends StatelessWidget {
  const ChatMessageTypeFilterBar({
    super.key,
    required this.filter,
    required this.resultCount,
    required this.dateJumpBusy,
    required this.onPickDate,
    required this.onClear,
  });

  final ChatMessageTypeFilter filter;
  final int resultCount;
  final bool dateJumpBusy;
  final Future<void> Function() onPickDate;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 430;
        return Material(
          color: scheme.surface,
          elevation: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
                bottom: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.xs,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: scheme.secondaryContainer,
                    foregroundColor: scheme.onSecondaryContainer,
                    child: Icon(filter.icon, size: 19),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          filter.emptyLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '当前记录 $resultCount 条',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  if (compact) ...[
                    _ToolbarIconAction(
                      tooltip: '按日期跳转',
                      busy: dateJumpBusy,
                      onPressed: dateJumpBusy ? null : () => onPickDate(),
                      icon: Icons.event_outlined,
                    ),
                  ] else ...[
                    TextButton.icon(
                      onPressed: dateJumpBusy ? null : () => onPickDate(),
                      icon: dateJumpBusy
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.event_outlined),
                      label: const Text('日期'),
                    ),
                  ],
                  IconButton(
                    tooltip: '退出类型浏览',
                    onPressed: onClear,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ToolbarIconAction extends StatelessWidget {
  const _ToolbarIconAction({
    required this.tooltip,
    required this.busy,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final bool busy;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: busy
          ? const SizedBox.square(
              dimension: AppIconSize.sm,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon),
    );
  }
}

class ChatTypeFilteredEmptyState extends StatelessWidget {
  const ChatTypeFilteredEmptyState({
    super.key,
    required this.filter,
    required this.loadingOlder,
    required this.reachedHistoryStart,
  });

  final ChatMessageTypeFilter filter;
  final bool loadingOlder;
  final bool reachedHistoryStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final searching = !reachedHistoryStart;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (searching)
            const SizedBox.square(
              dimension: 34,
              child: CircularProgressIndicator(strokeWidth: 2.6),
            )
          else
            Icon(filter.icon, size: 44, color: scheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.md),
          Text(
            searching ? '正在查找${filter.emptyLabel}' : '没有${filter.emptyLabel}',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            reachedHistoryStart
                ? '已检查到最早记录'
                : loadingOlder
                ? '正在从更早的聊天记录中补齐结果'
                : '将自动从历史记录中继续查找',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
