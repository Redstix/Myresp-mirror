import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import 'adaptive_scrollbar.dart';
import 'app_empty_state.dart';
import 'chat_avatar.dart';
import 'message_type_filter.dart';
import 'status_banner.dart';

String chatInfoSubtitle(ChatThread thread) {
  if (!thread.isGroup) return thread.subtitle.isEmpty ? '单聊' : thread.subtitle;
  final count = thread.membersCount > 0 ? '${thread.membersCount} 位成员' : '群聊';
  return thread.subtitle.isEmpty ? count : '$count · ${thread.subtitle}';
}

class ChatInfoAvatar extends StatelessWidget {
  const ChatInfoAvatar({super.key, required this.thread});
  final ChatThread thread;

  @override
  Widget build(BuildContext context) => ChatAvatar(
    title: thread.title,
    avatarUrl: thread.avatarUrl,
    isGroup: thread.isGroup,
    size: AppLayout.avatarLg,
  );
}

class ChatInfoTabBar extends StatelessWidget {
  const ChatInfoTabBar({super.key, required this.isGroup});
  final bool isGroup;

  @override
  Widget build(BuildContext context) {
    return TabBar(
      tabs: [
        const Tab(icon: Icon(Icons.tune_outlined), text: '设置'),
        const Tab(icon: Icon(Icons.search_outlined), text: '消息'),
        if (isGroup) const Tab(icon: Icon(Icons.groups_2_outlined), text: '成员'),
      ],
    );
  }
}

class ChatSettingsPane extends StatelessWidget {
  const ChatSettingsPane({
    super.key,
    required this.thread,
    required this.busy,
    required this.onPinnedChanged,
    required this.onMutedChanged,
    this.error,
  });

  final ChatThread thread;
  final bool busy;
  final String? error;
  final ValueChanged<bool> onPinnedChanged;
  final ValueChanged<bool> onMutedChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const PageStorageKey('chat-info-settings'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        if (error != null) ...[
          StatusBanner(message: error!, tone: AppFeedbackTone.error),
          const SizedBox(height: AppSpacing.md),
        ],
        const _PaneHeading(title: '会话设置', subtitle: '控制此会话在列表和通知中的行为'),
        const SizedBox(height: AppSpacing.md),
        _SurfaceCard(
          child: Column(
            children: [
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.push_pin_outlined),
                title: const Text('置顶会话'),
                subtitle: Text(thread.pinned ? '已固定在会话列表顶部' : '按最近消息排序'),
                value: thread.pinned,
                onChanged: busy ? null : onPinnedChanged,
              ),
              const Divider(height: 1, indent: 56),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.notifications_off_outlined),
                title: const Text('免打扰'),
                subtitle: Text(thread.muted ? '新消息不主动提醒' : '按系统通知设置提醒'),
                value: thread.muted,
                onChanged: busy ? null : onMutedChanged,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ChatMessageToolsPane extends StatelessWidget {
  const ChatMessageToolsPane({
    super.key,
    required this.messages,
    required this.busy,
    required this.onPickDate,
    required this.onBrowse,
    this.message,
  });

  final List<ChatMessage> messages;
  final bool busy;
  final String? message;
  final VoidCallback onPickDate;
  final ValueChanged<ChatMessageTypeFilter> onBrowse;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= AppLayout.mediumMin ? 3 : 2;
        return ListView(
          key: const PageStorageKey('chat-info-messages'),
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const _PaneHeading(title: '查找聊天记录', subtitle: '按日期定位，或只浏览某一种消息'),
            const SizedBox(height: AppSpacing.md),
            _SurfaceCard(
              child: ListTile(
                leading: const _IconBadge(icon: Icons.calendar_month_outlined),
                title: const Text('按日期定位'),
                subtitle: Text(_loadedRangeLabel(messages)),
                trailing: busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: busy ? null : onPickDate,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.sm),
              StatusBanner(message: message!, tone: AppFeedbackTone.info),
            ],
            const SizedBox(height: AppSpacing.xl),
            Text(
              '消息类型',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: AppSpacing.sm,
                mainAxisSpacing: AppSpacing.sm,
                childAspectRatio: columns == 3 ? 1.75 : 1.55,
              ),
              itemCount: ChatMessageTypeFilter.values.length,
              itemBuilder: (context, index) {
                final filter = ChatMessageTypeFilter.values[index];
                return _MessageTypeCard(
                  filter: filter,
                  count: filter.filter(messages).length,
                  onTap: () => onBrowse(filter),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class ChatGroupMembersPane extends StatefulWidget {
  const ChatGroupMembersPane({
    super.key,
    required this.group,
    required this.members,
    required this.contactDirectory,
    required this.currentUserId,
    required this.busy,
    required this.onRename,
    required this.onAddMembers,
    required this.onRemoveMembers,
    required this.onLeave,
    this.error,
    this.message,
  });

  final GroupInfo? group;
  final List<GroupMember> members;
  final Map<int, ContactProfile> contactDirectory;
  final int currentUserId;
  final bool busy;
  final String? error;
  final String? message;
  final VoidCallback? onRename;
  final VoidCallback? onAddMembers;
  final VoidCallback? onRemoveMembers;
  final VoidCallback? onLeave;

  @override
  State<ChatGroupMembersPane> createState() => _ChatGroupMembersPaneState();
}

class _ChatGroupMembersPaneState extends State<ChatGroupMembersPane> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_refresh);
  }

  @override
  void dispose() {
    _searchController.removeListener(_refresh);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= AppLayout.mediumMin;
        final children = <Widget>[
          Expanded(child: _buildMemberList()),
          if (wide) const VerticalDivider(width: 1),
          if (wide) SizedBox(width: 264, child: _buildManagement()),
        ];
        return wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              )
            : Column(
                children: [
                  Expanded(child: _buildMemberList()),
                  const Divider(height: 1),
                  _buildCompactActions(),
                ],
              );
      },
    );
  }

  Widget _buildMemberList() {
    final filtered = _filteredMembers();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _PaneHeading(
                      title: '群成员',
                      subtitle: '${widget.members.length} 位成员',
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: widget.busy ? null : widget.onAddMembers,
                    icon: const Icon(Icons.group_add_outlined),
                    label: const Text('添加成员'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: '搜索姓名、ID、班级或学校',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              if (widget.error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                StatusBanner(
                  message: widget.error!,
                  tone: AppFeedbackTone.error,
                ),
              ] else if (widget.message != null) ...[
                const SizedBox(height: AppSpacing.sm),
                StatusBanner(
                  message: widget.message!,
                  tone: AppFeedbackTone.success,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? AppEmptyState(
                  icon: widget.members.isEmpty
                      ? Icons.group_off_outlined
                      : Icons.search_off,
                  title: widget.members.isEmpty ? '没有成员数据' : '没有匹配成员',
                  compact: true,
                )
              : AdaptiveScrollbar(
                  controller: _scrollController,
                  child: ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final member = filtered[index];
                      return _MemberTile(
                        member: member,
                        profile: widget.contactDirectory[member.userId],
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildManagement() {
    final group = widget.group;
    if (group == null) {
      return const AppEmptyState(
        icon: Icons.info_outline,
        title: '群资料尚未加载',
        subtitle: '暂时无法管理此群聊',
        compact: true,
      );
    }
    final owner = group.creator == widget.currentUserId;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const _PaneHeading(title: '群聊管理', subtitle: '名称、成员与退出操作'),
        const SizedBox(height: AppSpacing.md),
        _ManagementTile(
          icon: Icons.edit_outlined,
          title: '修改群名称',
          onTap: widget.busy ? null : widget.onRename,
        ),
        _ManagementTile(
          icon: Icons.person_remove_outlined,
          title: '移除成员',
          onTap: widget.busy ? null : widget.onRemoveMembers,
        ),
        const SizedBox(height: AppSpacing.xl),
        Text('危险操作', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: widget.busy ? null : widget.onLeave,
          icon: Icon(owner ? Icons.delete_forever_outlined : Icons.logout),
          label: Text(owner ? '解散群聊' : '退出群聊'),
        ),
      ],
    );
  }

  Widget _buildCompactActions() {
    final group = widget.group;
    if (group == null) return const SizedBox.shrink();
    final owner = group.creator == widget.currentUserId;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: TextButton.icon(
              onPressed: widget.busy ? null : widget.onRename,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('改群名'),
            ),
          ),
          Expanded(
            child: TextButton.icon(
              onPressed: widget.busy ? null : widget.onRemoveMembers,
              icon: const Icon(Icons.person_remove_outlined),
              label: const Text('移除'),
            ),
          ),
          Expanded(
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: widget.busy ? null : widget.onLeave,
              icon: Icon(owner ? Icons.delete_forever_outlined : Icons.logout),
              label: Text(owner ? '解散' : '退出'),
            ),
          ),
        ],
      ),
    );
  }

  List<GroupMember> _filteredMembers() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return widget.members;
    return widget.members
        .where((member) {
          final profile = widget.contactDirectory[member.userId];
          return [
            member.userId,
            profile?.displayName,
            profile?.schoolName,
            profile?.className,
            profile?.roles.join(' '),
          ].join('\n').toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }
}

class _MessageTypeCard extends StatelessWidget {
  const _MessageTypeCard({
    required this.filter,
    required this.count,
    required this.onTap,
  });
  final ChatMessageTypeFilter filter;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = filter == ChatMessageTypeFilter.all
        ? '全部消息'
        : filter.emptyLabel;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _IconBadge(icon: filter.icon),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(
                filter == ChatMessageTypeFilter.all ? '完整记录' : '$count 条',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member, required this.profile});
  final GroupMember member;
  final ContactProfile? profile;

  @override
  Widget build(BuildContext context) {
    final name = profile?.displayName.trim();
    final title = name == null || name.isEmpty
        ? member.userId.toString()
        : name;
    final details = [
      'ID ${member.userId}',
      if (profile?.className.isNotEmpty == true) profile!.className,
      if (profile?.schoolName.isNotEmpty == true) profile!.schoolName,
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ChatAvatar(
        title: title,
        avatarUrl: profile?.avatar ?? '',
        isGroup: false,
        size: AppLayout.avatarMd,
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        details.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _ManagementTile extends StatelessWidget {
  const _ManagementTile({required this.icon, required this.title, this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

class _PaneHeading extends StatelessWidget {
  const _PaneHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        subtitle,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: AppElevation.level0,
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 19,
    backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
    foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
    child: Icon(icon, size: AppIconSize.sm),
  );
}

String _loadedRangeLabel(List<ChatMessage> messages) {
  if (messages.isEmpty) return '当前会话暂无消息';
  final first = messages.first.createdAt;
  final last = messages.last.createdAt;
  if (first == null || last == null) return '已加载 ${messages.length} 条消息';
  return '${chatInfoDateText(first)} 至 ${chatInfoDateText(last)}';
}

DateTime clampChatInfoDate(DateTime date) {
  final min = DateTime(2016);
  final max = DateTime.now().add(const Duration(days: 1));
  if (date.isBefore(min)) return min;
  if (date.isAfter(max)) return max;
  return date;
}

ChatMessage? firstChatMessageOnDate(List<ChatMessage> messages, DateTime date) {
  final range = _MessageDayRange.from(date);
  for (
    var index = _lowerBound(messages, range.startMillis);
    index < messages.length;
    index++
  ) {
    final message = messages[index];
    if (message.createdTime >= range.endMillis) break;
    if (message.createdTime >= range.startMillis) return message;
  }
  return null;
}

ChatMessage? nearestChatMessageToDate(
  List<ChatMessage> messages,
  DateTime date,
) {
  final target = DateTime(
    date.year,
    date.month,
    date.day,
  ).millisecondsSinceEpoch;
  ChatMessage? before;
  ChatMessage? after;
  for (final message in messages) {
    if (message.createdTime < target) {
      before = message;
    } else {
      after = message;
      break;
    }
  }
  if (before == null) return after;
  if (after == null) return before;
  return (after.createdTime - target).abs() <
          (target - before.createdTime).abs()
      ? after
      : before;
}

bool shouldLoadOlderForChatInfoDate(
  List<ChatMessage> messages,
  DateTime date, {
  required bool reachedHistoryStart,
}) {
  if (reachedHistoryStart || messages.isEmpty) return false;
  final valid = messages.where((message) => message.createdTime > 0);
  if (valid.isEmpty) return false;
  return valid.first.createdTime > _MessageDayRange.from(date).startMillis;
}

int _lowerBound(List<ChatMessage> messages, int target) {
  var low = 0;
  var high = messages.length;
  while (low < high) {
    final mid = low + ((high - low) >> 1);
    if (messages[mid].createdTime < target) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low;
}

String chatInfoDateText(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class _MessageDayRange {
  const _MessageDayRange(this.startMillis, this.endMillis);
  factory _MessageDayRange.from(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    return _MessageDayRange(
      start.millisecondsSinceEpoch,
      start.add(const Duration(days: 1)).millisecondsSinceEpoch,
    );
  }
  final int startMillis;
  final int endMillis;
}
