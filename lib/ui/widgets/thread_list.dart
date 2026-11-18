import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../theme/app_dimens.dart';
import '../theme/app_palette.dart';
import '../util/app_time.dart';
import 'adaptive_scrollbar.dart';
import 'app_empty_state.dart';
import 'chat_avatar.dart';

/// 列表项左侧留白：水平内边距 + 头像 + 间隙，用于分隔线缩进与对齐。
const double _tileLeadingInset =
    AppSpacing.md + _ThreadTile.avatarSize + AppSpacing.md;

class ThreadList extends StatefulWidget {
  const ThreadList({
    super.key,
    required this.threads,
    required this.selected,
    required this.contactDirectory,
    required this.currentUserId,
    required this.onSelected,
    this.showSelection = true,
  });

  final List<ChatThread> threads;
  final ChatThread? selected;
  final Map<int, ContactProfile> contactDirectory;
  final int currentUserId;
  final ValueChanged<ChatThread> onSelected;

  /// 是否高亮当前选中项（桌面双栏需要，移动端点击即跳转故无需常驻高亮）。
  final bool showSelection;

  @override
  State<ThreadList> createState() => _ThreadListState();
}

class _ThreadListState extends State<ThreadList> {
  final _searchController = TextEditingController();
  final _listController = ScrollController();
  _ThreadFilter _filter = _ThreadFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    _listController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredThreads;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: '搜索联系人或群聊',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _searchController,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    tooltip: '清空搜索',
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close, size: 18),
                  );
                },
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        _ThreadFilterBar(
          selected: _filter,
          counts: _ThreadFilterCounts.from(widget.threads),
          onChanged: (filter) => setState(() => _filter = filter),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: filtered.isEmpty
              ? _EmptyThreadList(
                  hasQuery: _searchController.text.isNotEmpty,
                  filter: _filter,
                )
              : AdaptiveScrollbar(
                  controller: _listController,
                  child: ListView.separated(
                    key: const PageStorageKey('thread-list'),
                    controller: _listController,
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    itemCount: filtered.length,
                    separatorBuilder: (context, _) =>
                        const Divider(indent: _tileLeadingInset, height: 0),
                    itemBuilder: (context, index) {
                      final thread = filtered[index];
                      final selected =
                          widget.showSelection &&
                          widget.selected?.session.storageKey ==
                              thread.session.storageKey;
                      return _ThreadTile(
                        thread: thread,
                        selected: selected,
                        subtitle: _previewText(thread),
                        onTap: () => widget.onSelected(thread),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  List<ChatThread> get _filteredThreads {
    final query = _searchController.text.trim().toLowerCase();
    final byFilter = widget.threads.where(_filter.accepts);
    if (query.isEmpty) return byFilter.toList(growable: false);
    return byFilter
        .where((thread) => _matchesQuery(thread, query))
        .toList(growable: false);
  }

  bool _matchesQuery(ChatThread thread, String query) {
    return thread.title.toLowerCase().contains(query) ||
        thread.subtitle.toLowerCase().contains(query) ||
        _previewText(thread).toLowerCase().contains(query) ||
        thread.session.id.toString().contains(query);
  }

  String _previewText(ChatThread thread) {
    final latest = thread.latestMessage;
    if (latest != null) return _latestMessagePreview(thread, latest);
    if (thread.isGroup) {
      final count = thread.membersCount <= 0
          ? ''
          : ' · ${thread.membersCount} 人';
      return '${thread.subtitle.isEmpty ? '群聊' : thread.subtitle}$count';
    }
    return thread.subtitle.isEmpty ? '单聊' : thread.subtitle;
  }

  String _latestMessagePreview(ChatThread thread, ChatMessage message) {
    final preview = thread.preview;
    if (!thread.isGroup) return preview;
    if (message.fromId == widget.currentUserId) return '你: $preview';
    final profile = widget.contactDirectory[message.fromId];
    final name = profile?.displayName.trim();
    if (name == null || name.isEmpty) return preview;
    return '$name: $preview';
  }
}

enum _ThreadFilter {
  all(Icons.forum_outlined, '全部'),
  groups(Icons.groups_2_outlined, '群聊'),
  contacts(Icons.person_outline, '联系人'),
  pinned(Icons.push_pin_outlined, '置顶');

  const _ThreadFilter(this.icon, this.label);

  final IconData icon;
  final String label;

  bool accepts(ChatThread thread) {
    return switch (this) {
      _ThreadFilter.all => true,
      _ThreadFilter.groups => thread.isGroup,
      _ThreadFilter.contacts => !thread.isGroup,
      _ThreadFilter.pinned => thread.pinned,
    };
  }

  String emptyTitle() {
    return switch (this) {
      _ThreadFilter.all => '没有可用会话',
      _ThreadFilter.groups => '没有群聊',
      _ThreadFilter.contacts => '没有联系人会话',
      _ThreadFilter.pinned => '没有置顶会话',
    };
  }
}

class _ThreadFilterCounts {
  const _ThreadFilterCounts({
    required this.all,
    required this.groups,
    required this.contacts,
    required this.pinned,
  });

  final int all;
  final int groups;
  final int contacts;
  final int pinned;

  factory _ThreadFilterCounts.from(List<ChatThread> threads) {
    return _ThreadFilterCounts(
      all: threads.length,
      groups: threads.where((thread) => thread.isGroup).length,
      contacts: threads.where((thread) => !thread.isGroup).length,
      pinned: threads.where((thread) => thread.pinned).length,
    );
  }

  int countFor(_ThreadFilter filter) {
    return switch (filter) {
      _ThreadFilter.all => all,
      _ThreadFilter.groups => groups,
      _ThreadFilter.contacts => contacts,
      _ThreadFilter.pinned => pinned,
    };
  }
}

class _ThreadFilterBar extends StatelessWidget {
  const _ThreadFilterBar({
    required this.selected,
    required this.counts,
    required this.onChanged,
  });

  final _ThreadFilter selected;
  final _ThreadFilterCounts counts;
  final ValueChanged<_ThreadFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: _ThreadFilter.values.length,
        separatorBuilder: (context, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final filter = _ThreadFilter.values[index];
          return _FilterChip(
            icon: filter.icon,
            label: filter.label,
            count: counts.countFor(filter),
            selected: filter == selected,
            onTap: () => onChanged(filter),
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = selected
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest.withValues(alpha: AppOpacity.secondary);
    final foreground = selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    return Material(
      color: background,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: AppIconSize.xs, color: foreground),
              const SizedBox(width: AppSpacing.xs + 2),
              Text(
                count > 0 ? '$label $count' : label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: foreground,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({
    required this.thread,
    required this.selected,
    required this.subtitle,
    required this.onTap,
  });

  static const double avatarSize = 52;

  final ChatThread thread;
  final bool selected;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = context.palette;
    final time = formatThreadTimestamp(thread.lastActivityTime);
    final hasUnread = thread.hasUnread;

    return Material(
      color: selected ? palette.threadSelected : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 9,
          ),
          child: Row(
            children: [
              ChatAvatar(
                title: thread.title,
                avatarUrl: thread.avatarUrl,
                isGroup: thread.isGroup,
                size: avatarSize,
                selected: selected,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            thread.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: hasUnread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (time.isNotEmpty) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            time,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: hasUnread
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                              fontWeight: hasUnread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (hasUnread) ...[
                          const SizedBox(width: AppSpacing.sm),
                          _UnreadBadge(
                            count: thread.unreadCount,
                            muted: thread.muted,
                          ),
                        ],
                        if (thread.pinned) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Icon(
                            Icons.push_pin,
                            size: 14,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count, required this.muted});

  final int count;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = count > 99 ? '99+' : count.toString();
    final background = muted ? scheme.surfaceContainerHighest : scheme.primary;
    final foreground = muted ? scheme.onSurfaceVariant : scheme.onPrimary;

    return Semantics(
      label: muted ? '$label 条静音未读消息' : '$label 条未读消息',
      child: Container(
        key: ValueKey('thread-unread-badge-$label'),
        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 7),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: background,
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _EmptyThreadList extends StatelessWidget {
  const _EmptyThreadList({required this.hasQuery, required this.filter});

  final bool hasQuery;
  final _ThreadFilter filter;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: hasQuery ? Icons.search_off : Icons.forum_outlined,
      title: hasQuery ? '没有匹配会话' : filter.emptyTitle(),
      subtitle: hasQuery ? '换个关键词再试试' : '刷新后会显示联系人和群聊',
      compact: true,
    );
  }
}
