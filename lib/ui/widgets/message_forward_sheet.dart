import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../state/conversation_controller.dart';
import '../theme/app_dimens.dart';
import 'chat_avatar.dart';

Future<List<ChatThread>?> showMessageForwardSheet({
  required BuildContext context,
  required ConversationController controller,
  int messageCount = 1,
}) {
  return showModalBottomSheet<List<ChatThread>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) =>
        MessageForwardSheet(controller: controller, messageCount: messageCount),
  );
}

class MessageForwardSheet extends StatefulWidget {
  const MessageForwardSheet({
    super.key,
    required this.controller,
    required this.messageCount,
  });

  final ConversationController controller;
  final int messageCount;

  @override
  State<MessageForwardSheet> createState() => _MessageForwardSheetState();
}

class _MessageForwardSheetState extends State<MessageForwardSheet> {
  final _searchController = TextEditingController();
  final Set<String> _selectedKeys = {};
  String _query = '';

  ConversationController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_handleSearchChanged);
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_handleSearchChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return SizedBox(
      height: height * 0.86,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ForwardHeader(messageCount: widget.messageCount),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: SearchBar(
                  controller: _searchController,
                  leading: const Icon(Icons.search),
                  hintText: '搜索会话',
                  trailing: [
                    if (_query.isNotEmpty)
                      IconButton(
                        tooltip: '清空',
                        onPressed: _searchController.clear,
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) {
                    final threads = _filteredThreads(controller.threads);
                    if (threads.isEmpty) {
                      return const _ForwardEmptyState();
                    }
                    return ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: threads.length,
                      itemBuilder: (context, index) {
                        final thread = threads[index];
                        final selected = _selectedKeys.contains(
                          thread.session.storageKey,
                        );
                        return _ForwardThreadTile(
                          thread: thread,
                          selected: selected,
                          onTap: () => _toggle(thread),
                        );
                      },
                    );
                  },
                ),
              ),
              _ForwardSelectionBar(
                selectedThreads: _selectedThreads,
                onRemove: (thread) => _toggle(thread),
                onCancel: () => Navigator.of(context).pop(),
                onSend: _selectedKeys.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(_selectedThreads),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<ChatThread> get _selectedThreads {
    final byKey = {
      for (final thread in controller.threads)
        thread.session.storageKey: thread,
    };
    return _selectedKeys
        .map((key) => byKey[key])
        .whereType<ChatThread>()
        .toList(growable: false);
  }

  List<ChatThread> _filteredThreads(List<ChatThread> threads) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return threads;
    return threads
        .where((thread) {
          return thread.title.toLowerCase().contains(query) ||
              thread.subtitle.toLowerCase().contains(query) ||
              thread.preview.toLowerCase().contains(query) ||
              thread.session.id.toString().contains(query);
        })
        .toList(growable: false);
  }

  void _toggle(ChatThread thread) {
    final key = thread.session.storageKey;
    setState(() {
      if (!_selectedKeys.add(key)) {
        _selectedKeys.remove(key);
      }
    });
  }

  void _handleSearchChanged() {
    setState(() => _query = _searchController.text);
  }
}

class _ForwardHeader extends StatelessWidget {
  const _ForwardHeader({required this.messageCount});

  final int messageCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              messageCount > 1 ? '转发 $messageCount 条消息' : '转发消息',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: '关闭',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

class _ForwardThreadTile extends StatelessWidget {
  const _ForwardThreadTile({
    required this.thread,
    required this.selected,
    required this.onTap,
  });

  final ChatThread thread;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.42)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              ChatAvatar(
                title: thread.title,
                avatarUrl: thread.avatarUrl,
                isGroup: thread.isGroup,
                size: AppLayout.avatarMd,
                selected: selected,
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
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      thread.preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Checkbox(value: selected, onChanged: (_) => onTap()),
            ],
          ),
        ),
      ),
    );
  }
}

class _ForwardSelectionBar extends StatelessWidget {
  const _ForwardSelectionBar({
    required this.selectedThreads,
    required this.onRemove,
    required this.onCancel,
    required this.onSend,
  });

  final List<ChatThread> selectedThreads;
  final ValueChanged<ChatThread> onRemove;
  final VoidCallback onCancel;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: selectedThreads.isEmpty
                    ? Text(
                        '选择接收会话',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final thread in selectedThreads)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: AppSpacing.sm,
                                ),
                                child: InputChip(
                                  avatar: Icon(
                                    thread.isGroup
                                        ? Icons.groups_outlined
                                        : Icons.person_outline,
                                    size: 18,
                                  ),
                                  label: Text(thread.title),
                                  onDeleted: () => onRemove(thread),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(width: AppSpacing.md),
              TextButton(onPressed: onCancel, child: const Text('取消')),
              const SizedBox(width: AppSpacing.sm),
              FilledButton.icon(
                onPressed: onSend,
                icon: const Icon(Icons.send),
                label: const Text('发送'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ForwardEmptyState extends StatelessWidget {
  const _ForwardEmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Text(
        '没有匹配的会话',
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}
