import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_controller_provider.dart';
import '../../state/controller_providers.dart';
import '../theme/app_dimens.dart';
import 'create_group_view.dart';
import 'friend_requests_view.dart';
import 'friend_search_view.dart';

Future<void> showContactToolsSheet({
  required BuildContext context,
  int initialIndex = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ContactToolsSheet(initialIndex: initialIndex),
  );
}

class ContactToolsSheet extends ConsumerWidget {
  const ContactToolsSheet({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contactTools = ref.watch(contactToolsControllerProvider);
    final bootstrap = ref.watch(bootstrapControllerProvider);
    final currentUserId = ref.read(appControllerProvider).currentUserId;
    final height = MediaQuery.sizeOf(context).height;
    return DefaultTabController(
      length: 3,
      initialIndex: initialIndex.clamp(0, 2),
      child: SizedBox(
        height: height * 0.88,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                          '联系人管理',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                const TabBar(
                  tabs: [
                    Tab(icon: Icon(Icons.person_search_outlined), text: '搜索'),
                    Tab(
                      icon: Icon(Icons.mark_email_unread_outlined),
                      text: '申请',
                    ),
                    Tab(icon: Icon(Icons.group_add_outlined), text: '建群'),
                  ],
                ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: Listenable.merge([contactTools, bootstrap]),
                    builder: (context, _) => TabBarView(
                      children: [
                        FriendSearchView(
                          controller: contactTools,
                          contactDirectory: bootstrap.contactDirectory,
                          currentUserId: currentUserId,
                        ),
                        FriendRequestsView(
                          controller: contactTools,
                          currentUserId: currentUserId,
                        ),
                        CreateGroupView(
                          controller: contactTools,
                          contactDirectory: bootstrap.contactDirectory,
                          currentUserId: currentUserId,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
