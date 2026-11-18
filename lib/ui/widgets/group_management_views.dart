import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../state/contact_search_controller.dart';
import '../../state/group_management_controller.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import 'app_sheet_scaffold.dart';
import 'app_empty_state.dart';
import 'contact_search_widgets.dart';
import 'status_banner.dart';

enum GroupMemberPickerMode { add, remove }

Future<void> showRenameGroupDialog({
  required BuildContext context,
  required GroupManagementController controller,
  required GroupInfo group,
}) async {
  final textController = TextEditingController(text: group.name);
  try {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => AlertDialog(
          title: const Text('修改群名称'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: textController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(labelText: '群聊名称'),
                onSubmitted: controller.busy
                    ? null
                    : (_) async {
                        final ok = await controller.renameGroup(
                          group.session,
                          textController.text,
                        );
                        if (ok && dialogContext.mounted) {
                          Navigator.of(dialogContext).pop();
                        }
                      },
              ),
              if (controller.error != null) ...[
                const SizedBox(height: AppSpacing.md),
                StatusBanner(
                  message: controller.error!,
                  tone: AppFeedbackTone.error,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: controller.busy
                  ? null
                  : () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: controller.busy
                  ? null
                  : () async {
                      final ok = await controller.renameGroup(
                        group.session,
                        textController.text,
                      );
                      if (ok && dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                    },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  } finally {
    textController.dispose();
  }
}

Future<void> showGroupMemberPicker({
  required BuildContext context,
  required GroupManagementController controller,
  required GroupInfo group,
  required Map<int, ContactProfile> contactDirectory,
  required int currentUserId,
  required GroupMemberPickerMode mode,
}) {
  return showAppSheet<void>(
    context: context,
    builder: (context) => AppSheetScaffold(
      title: mode == GroupMemberPickerMode.add ? '添加群成员' : '移除群成员',
      maxWidth: 680,
      bodyPadding: EdgeInsets.zero,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: _GroupMemberPicker(
          controller: controller,
          group: group,
          contactDirectory: contactDirectory,
          currentUserId: currentUserId,
          mode: mode,
        ),
      ),
    ),
  );
}

Future<bool?> showLeaveOrDissolveGroupDialog({
  required BuildContext context,
  required bool owner,
}) {
  var syncDeleteHistory = false;
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(owner ? '解散群聊' : '退出群聊'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(owner ? '解散后所有成员都无法继续使用此群聊。' : '退出后你将无法继续接收此群聊消息。'),
            if (owner) ...[
              const SizedBox(height: AppSpacing.md),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: syncDeleteHistory,
                onChanged: (value) =>
                    setDialogState(() => syncDeleteHistory = value ?? false),
                title: const Text('同步删除群成员的该群聊天记录'),
                subtitle: const Text('高风险操作，默认关闭'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(owner ? syncDeleteHistory : false),
            child: Text(owner ? '确认解散' : '确认退出'),
          ),
        ],
      ),
    ),
  );
}

class _GroupMemberPicker extends StatefulWidget {
  const _GroupMemberPicker({
    required this.controller,
    required this.group,
    required this.contactDirectory,
    required this.currentUserId,
    required this.mode,
  });

  final GroupManagementController controller;
  final GroupInfo group;
  final Map<int, ContactProfile> contactDirectory;
  final int currentUserId;
  final GroupMemberPickerMode mode;

  @override
  State<_GroupMemberPicker> createState() => _GroupMemberPickerState();
}

class _GroupMemberPickerState extends State<_GroupMemberPicker> {
  final _localSearchController = TextEditingController();
  final Set<int> _selected = {};
  late final ContactSearchController _globalSearch;
  bool _global = false;

  bool get _adding => widget.mode == GroupMemberPickerMode.add;

  @override
  void initState() {
    super.initState();
    _globalSearch = widget.controller.createContactSearchController();
    _localSearchController.addListener(_refresh);
  }

  @override
  void dispose() {
    _localSearchController.removeListener(_refresh);
    _localSearchController.dispose();
    _globalSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.controller, _globalSearch]),
      builder: (context, _) => Column(
        children: [
          if (_adding)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.contacts_outlined),
                    label: Text('本地联系人'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.public),
                    label: Text('全局用户'),
                  ),
                ],
                selected: {_global},
                onSelectionChanged: (value) {
                  setState(() => _global = value.single);
                },
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          if (!_global)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: TextField(
                controller: _localSearchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: _adding ? '搜索本地联系人' : '搜索现有成员',
                ),
              ),
            )
          else
            ContactSearchBar(
              controller: _globalSearch,
              onSearch: _globalSearch.search,
              labelText: '搜索全局用户 ID / 姓名',
            ),
          const SizedBox(height: AppSpacing.sm),
          if (widget.controller.error != null)
            StatusBanner(
              message: widget.controller.error!,
              tone: AppFeedbackTone.error,
            ),
          Expanded(child: _global ? _buildGlobal() : _buildLocal()),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _selected.isEmpty || widget.controller.busy
                    ? null
                    : _submit,
                icon: widget.controller.busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _adding
                            ? Icons.group_add_outlined
                            : Icons.person_remove_outlined,
                      ),
                label: Text('${_adding ? '添加' : '移除'} ${_selected.length} 人'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocal() {
    final candidates = _localCandidates();
    if (candidates.isEmpty) {
      return AppEmptyState(
        icon: _adding ? Icons.person_search_outlined : Icons.group_off_outlined,
        title: _adding ? '没有可添加的本地联系人' : '没有可移除的成员',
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
      itemCount: candidates.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final profile = candidates[index];
        return CheckboxListTile(
          value: _selected.contains(profile.userId),
          onChanged: (value) => _toggle(profile.userId, value ?? false),
          title: Text(profile.displayName),
          subtitle: Text('ID ${profile.userId}'),
          controlAffinity: ListTileControlAffinity.trailing,
        );
      },
    );
  }

  Widget _buildGlobal() {
    return ContactSearchResultsView(
      controller: _globalSearch,
      initialIcon: Icons.public,
      initialTitle: '搜索全局用户并选择成员',
      emptyTitle: '没有找到用户',
      itemBuilder: (context, result) {
        final activeIds = widget.group.activeMembers
            .map((member) => member.userId)
            .toSet();
        final enabled =
            result.id > 0 &&
            result.id != widget.currentUserId &&
            !activeIds.contains(result.id);
        return ContactSearchUserTile(
          result: result,
          enabled: enabled,
          onTap: enabled
              ? () => _toggle(result.id, !_selected.contains(result.id))
              : null,
          trailing: Checkbox(
            value: _selected.contains(result.id),
            onChanged: enabled
                ? (value) => _toggle(result.id, value ?? false)
                : null,
          ),
        );
      },
    );
  }

  List<ContactProfile> _localCandidates() {
    final activeIds = widget.group.activeMembers
        .map((member) => member.userId)
        .toSet();
    final profiles = <ContactProfile>[];
    if (_adding) {
      profiles.addAll(
        widget.contactDirectory.values.where(
          (profile) =>
              profile.userId != widget.currentUserId &&
              !activeIds.contains(profile.userId),
        ),
      );
    } else {
      for (final userId in activeIds) {
        if (userId == widget.currentUserId) continue;
        profiles.add(
          widget.contactDirectory[userId] ??
              ContactProfile(
                userId: userId,
                name: '用户 $userId',
                avatar: '',
                roles: const [],
                schoolName: '',
                className: '',
                remarkName: '',
              ),
        );
      }
    }
    profiles.sort((a, b) => a.displayName.compareTo(b.displayName));
    final query = _localSearchController.text.trim().toLowerCase();
    if (query.isEmpty) return profiles;
    return profiles
        .where((profile) {
          return '${profile.userId}\n${profile.displayName}\n${profile.schoolName}\n${profile.className}'
              .toLowerCase()
              .contains(query);
        })
        .toList(growable: false);
  }

  void _toggle(int userId, bool selected) {
    setState(() {
      if (selected) {
        _selected.add(userId);
      } else {
        _selected.remove(userId);
      }
    });
  }

  Future<void> _submit() async {
    final ok = _adding
        ? await widget.controller.addMembers(widget.group.session, _selected)
        : await widget.controller.removeMembers(
            widget.group.session,
            _selected,
          );
    if (ok && mounted) Navigator.of(context).pop();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }
}
