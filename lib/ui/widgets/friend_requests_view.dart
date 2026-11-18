import 'package:flutter/material.dart';

import '../../data/contact_tools_models.dart';
import '../../state/contact_tools_controller.dart';
import '../../state/conversation_controller.dart' show LoadStatus;
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import '../util/app_time.dart';
import 'app_empty_state.dart';
import 'status_banner.dart';

class FriendRequestsView extends StatefulWidget {
  const FriendRequestsView({
    super.key,
    required this.controller,
    required this.currentUserId,
  });

  final ContactToolsController controller;
  final int currentUserId;

  @override
  State<FriendRequestsView> createState() => _FriendRequestsViewState();
}

class _FriendRequestsViewState extends State<FriendRequestsView> {
  var _requestedInitialLoad = false;

  ContactToolsController get controller => widget.controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requestedInitialLoad) return;
    _requestedInitialLoad = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && controller.friendRequests.isEmpty) {
        controller.loadFriendRequests();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final loading = controller.friendRequestsStatus == LoadStatus.loading;
    final requests = controller.friendRequests
        .where((request) => !request.deleted)
        .toList(growable: false);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '好友申请',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: loading
                    ? null
                    : () => controller.loadFriendRequests(),
                icon: loading
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                label: const Text('刷新'),
              ),
            ],
          ),
        ),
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
          child: _RequestList(
            controller: controller,
            currentUserId: widget.currentUserId,
            requests: requests,
            loading: loading,
          ),
        ),
      ],
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({
    required this.controller,
    required this.currentUserId,
    required this.requests,
    required this.loading,
  });

  final ContactToolsController controller;
  final int currentUserId;
  final List<FriendRequestEntry> requests;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (loading && requests.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (requests.isEmpty) {
      return const AppEmptyState(
        icon: Icons.mark_email_read_outlined,
        title: '暂无好友申请',
        compact: true,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      itemCount: requests.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        return _RequestTile(
          controller: controller,
          currentUserId: currentUserId,
          request: requests[index],
        );
      },
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({
    required this.controller,
    required this.currentUserId,
    required this.request,
  });

  final ContactToolsController controller;
  final int currentUserId;
  final FriendRequestEntry request;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final busy = controller.friendRequestActionStatus == LoadStatus.loading;
    final canAgree = request.canAgree(currentUserId);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      leading: CircleAvatar(
        backgroundColor: scheme.tertiaryContainer,
        foregroundColor: scheme.onTertiaryContainer,
        child: Text(_initial(request.displayNameFor(currentUserId))),
      ),
      title: Text(
        request.displayNameFor(currentUserId),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(request.directionLabelFor(currentUserId)),
          const SizedBox(height: 2),
          Text(
            _requestMeta(request),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (request.msg.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              request.msg.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
      trailing: canAgree
          ? FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => controller.agreeFriendRequest(request),
              icon: const Icon(Icons.check),
              label: const Text('同意'),
            )
          : Chip(
              label: Text(request.status.label),
              visualDensity: VisualDensity.compact,
            ),
    );
  }

  String _requestMeta(FriendRequestEntry request) {
    final time = request.createdDate > 0
        ? formatThreadTimestamp(request.createdDate)
        : '';
    if (time.isEmpty) return request.status.label;
    return '$time · ${request.status.label}';
  }
}

String _initial(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.characters.first.toUpperCase();
}
