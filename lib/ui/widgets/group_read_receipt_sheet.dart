import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../data/read_receipts.dart';
import '../theme/app_dimens.dart';
import 'chat_avatar.dart';

Future<void> showGroupReadReceiptSheet({
  required BuildContext context,
  required MessageReadReceipt receipt,
  required Map<int, ContactProfile> contactDirectory,
}) {
  if (receipt.kind != MessageReadReceiptKind.group) {
    return Future.value();
  }

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _GroupReadReceiptSheet(
      receipt: receipt,
      contactDirectory: contactDirectory,
    ),
  );
}

class _GroupReadReceiptSheet extends StatelessWidget {
  const _GroupReadReceiptSheet({
    required this.receipt,
    required this.contactDirectory,
  });

  final MessageReadReceipt receipt;
  final Map<int, ContactProfile> contactDirectory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight, minHeight: 320),
      child: DefaultTabController(
        length: 2,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '群聊已读状态',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            TabBar(
              tabs: [
                Tab(text: '已读(${receipt.readCount})'),
                Tab(text: '未读(${receipt.unreadCount})'),
              ],
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            Expanded(
              child: TabBarView(
                children: [
                  _MemberList(
                    memberIds: receipt.readMemberIds,
                    contactDirectory: contactDirectory,
                    emptyText: '暂无成员已读',
                  ),
                  _MemberList(
                    memberIds: receipt.unreadMemberIds,
                    contactDirectory: contactDirectory,
                    emptyText: '暂无成员未读',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberList extends StatelessWidget {
  const _MemberList({
    required this.memberIds,
    required this.contactDirectory,
    required this.emptyText,
  });

  final List<int> memberIds;
  final Map<int, ContactProfile> contactDirectory;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (memberIds.isEmpty) {
      return Center(
        child: Text(
          emptyText,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      itemCount: memberIds.length,
      separatorBuilder: (context, index) => const SizedBox(height: 2),
      itemBuilder: (context, index) {
        final userId = memberIds[index];
        final profile = contactDirectory[userId];
        final name = _displayName(userId, profile);
        return ListTile(
          leading: ChatAvatar(
            title: name,
            avatarUrl: profile?.avatar ?? '',
            isGroup: false,
            size: 40,
          ),
          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: profile?.className.trim().isNotEmpty == true
              ? Text(
                  profile!.className.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : null,
          dense: true,
        );
      },
    );
  }

  String _displayName(int userId, ContactProfile? profile) {
    final name = profile?.displayName.trim();
    if (name != null && name.isNotEmpty) return name;
    return userId.toString();
  }
}
