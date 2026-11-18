import 'package:flutter/material.dart';

import '../../data/contact_tools_models.dart';
import '../../data/models.dart';
import '../../state/contact_tools_controller.dart';
import '../../state/conversation_controller.dart' show LoadStatus;
import '../util/app_feedback.dart';
import 'contact_search_widgets.dart';
import 'status_banner.dart';

class FriendSearchView extends StatelessWidget {
  const FriendSearchView({
    super.key,
    required this.controller,
    required this.contactDirectory,
    required this.currentUserId,
  });

  final ContactToolsController controller;
  final Map<int, ContactProfile> contactDirectory;
  final int currentUserId;

  @override
  Widget build(BuildContext context) {
    final search = controller.contactSearch;
    return ListenableBuilder(
      listenable: search,
      builder: (context, _) => Column(
        children: [
          ContactSearchBar(
            controller: search,
            onSearch: controller.searchContacts,
          ),
          if (search.error != null)
            StatusBanner(message: search.error!, tone: AppFeedbackTone.error),
          if (controller.contactToolsError != null)
            StatusBanner(
              message: controller.contactToolsError!,
              tone: AppFeedbackTone.error,
            ),
          if (controller.contactToolsMessage != null)
            StatusBanner(
              message: controller.contactToolsMessage!,
              tone: AppFeedbackTone.success,
            ),
          Expanded(
            child: ContactSearchResultsView(
              controller: search,
              initialTitle: '搜索用户后发送好友申请',
              emptyTitle: '没有找到用户',
              itemBuilder: (context, result) => _SearchResultTile(
                controller: controller,
                contactDirectory: contactDirectory,
                currentUserId: currentUserId,
                result: result,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({
    required this.controller,
    required this.contactDirectory,
    required this.currentUserId,
    required this.result,
  });

  final ContactToolsController controller;
  final Map<int, ContactProfile> contactDirectory;
  final int currentUserId;
  final ContactSearchResult result;

  @override
  Widget build(BuildContext context) {
    final state = _friendState();
    final busy = controller.friendRequestActionStatus == LoadStatus.loading;
    return ContactSearchUserTile(
      result: result,
      trailing: FilledButton.tonalIcon(
        onPressed: state.enabled && !busy
            ? () => controller.sendFriendRequest(result.id)
            : null,
        icon: Icon(state.icon),
        label: Text(state.label),
      ),
    );
  }

  _FriendActionState _friendState() {
    if (result.id == currentUserId) {
      return const _FriendActionState(
        label: '自己',
        icon: Icons.person_outline,
        enabled: false,
      );
    }
    if (contactDirectory.containsKey(result.id)) {
      return const _FriendActionState(
        label: '已添加',
        icon: Icons.check,
        enabled: false,
      );
    }
    final pending = controller.friendRequests.any(
      (request) => request.isPending && request.involvesUser(result.id),
    );
    if (pending) {
      return const _FriendActionState(
        label: '已申请',
        icon: Icons.schedule,
        enabled: false,
      );
    }
    return const _FriendActionState(
      label: '添加',
      icon: Icons.person_add_alt_1_outlined,
      enabled: true,
    );
  }
}

class _FriendActionState {
  const _FriendActionState({
    required this.label,
    required this.icon,
    required this.enabled,
  });

  final String label;
  final IconData icon;
  final bool enabled;
}
