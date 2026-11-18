import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../state/contact_search_controller.dart';
import '../../state/contact_tools_controller.dart';
import '../../state/conversation_controller.dart' show LoadStatus;
import '../media/cached_image_provider.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import 'app_empty_state.dart';
import 'contact_search_widgets.dart';
import 'status_banner.dart';

enum _GroupCandidateSource { local, global }

class CreateGroupView extends StatefulWidget {
  const CreateGroupView({
    super.key,
    required this.controller,
    required this.contactDirectory,
    required this.currentUserId,
  });

  final ContactToolsController controller;
  final Map<int, ContactProfile> contactDirectory;
  final int currentUserId;

  @override
  State<CreateGroupView> createState() => _CreateGroupViewState();
}

class _CreateGroupViewState extends State<CreateGroupView> {
  final _nameController = TextEditingController();
  final _localSearchController = TextEditingController();
  final Map<int, String> _selectedUsers = {};
  late final ContactSearchController _globalSearch;
  var _source = _GroupCandidateSource.local;

  ContactToolsController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _globalSearch = controller.createContactSearchController();
    _localSearchController.addListener(_handleLocalSearchChanged);
  }

  @override
  void dispose() {
    _localSearchController.removeListener(_handleLocalSearchChanged);
    _globalSearch.dispose();
    _nameController.dispose();
    _localSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _globalSearch,
      builder: (context, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final busy = controller.groupCreateStatus == LoadStatus.loading;
    final canCreate =
        !busy &&
        _selectedUsers.isNotEmpty &&
        _nameController.text.trim().isNotEmpty;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            children: [
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.groups_2_outlined),
                  labelText: '群聊名称',
                  suffixText: '${_selectedUsers.length + 1} 人',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<_GroupCandidateSource>(
                  segments: const [
                    ButtonSegment(
                      value: _GroupCandidateSource.local,
                      icon: Icon(Icons.contacts_outlined),
                      label: Text('本地联系人'),
                    ),
                    ButtonSegment(
                      value: _GroupCandidateSource.global,
                      icon: Icon(Icons.public),
                      label: Text('全局用户'),
                    ),
                  ],
                  selected: {_source},
                  onSelectionChanged: (selection) {
                    setState(() => _source = selection.single);
                  },
                ),
              ),
              if (_source == _GroupCandidateSource.local) ...[
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _localSearchController,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: '搜索本地联系人',
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_selectedUsers.isNotEmpty)
          _SelectedUsersBar(
            users: _selectedUsers,
            onDeleted: (userId) => _setSelected(userId, false, ''),
          ),
        if (_source == _GroupCandidateSource.global)
          ContactSearchBar(
            controller: _globalSearch,
            onSearch: _globalSearch.search,
            labelText: '搜索全局用户 ID / 姓名',
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
          ),
        if (_source == _GroupCandidateSource.global &&
            _globalSearch.error != null)
          StatusBanner(
            message: _globalSearch.error!,
            tone: AppFeedbackTone.error,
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
          child: _source == _GroupCandidateSource.local
              ? _buildLocalCandidates()
              : _buildGlobalCandidates(),
        ),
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
              onPressed: canCreate ? _createGroup : null,
              icon: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.group_add_outlined),
              label: const Text('创建群聊'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLocalCandidates() {
    final contacts = _filteredContacts();
    if (contacts.isEmpty) {
      return const AppEmptyState(
        icon: Icons.group_off_outlined,
        title: '没有可选择的本地联系人',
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
      itemCount: contacts.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final contact = contacts[index];
        return _ContactSelectTile(
          contact: contact,
          selected: _selectedUsers.containsKey(contact.userId),
          onChanged: (selected) =>
              _setSelected(contact.userId, selected, contact.displayName),
        );
      },
    );
  }

  Widget _buildGlobalCandidates() {
    return ContactSearchResultsView(
      controller: _globalSearch,
      initialIcon: Icons.public,
      initialTitle: '搜索全局用户并选择群成员',
      emptyTitle: '没有找到用户',
      itemBuilder: (context, result) {
        final isSelf = result.id == widget.currentUserId;
        final selectable = result.id > 0 && !isSelf;
        final selected = _selectedUsers.containsKey(result.id);
        return ContactSearchUserTile(
          result: result,
          enabled: selectable,
          onTap: selectable
              ? () => _setSelected(result.id, !selected, result.displayName)
              : null,
          trailing: isSelf
              ? const Chip(
                  label: Text('自己'),
                  visualDensity: VisualDensity.compact,
                )
              : Checkbox(
                  value: selected,
                  onChanged: selectable
                      ? (value) => _setSelected(
                          result.id,
                          value ?? false,
                          result.displayName,
                        )
                      : null,
                ),
        );
      },
    );
  }

  List<ContactProfile> _filteredContacts() {
    final query = _localSearchController.text.trim().toLowerCase();
    final contacts = widget.contactDirectory.values
        .where((contact) => contact.userId != widget.currentUserId)
        .toList();
    contacts.sort((a, b) => a.displayName.compareTo(b.displayName));
    if (query.isEmpty) return contacts;
    return contacts
        .where((contact) {
          final haystack = [
            contact.userId.toString(),
            contact.displayName,
            contact.name,
            contact.remarkName,
            contact.schoolName,
            contact.className,
            ...contact.roles,
          ].join('\n').toLowerCase();
          return haystack.contains(query);
        })
        .toList(growable: false);
  }

  void _handleLocalSearchChanged() {
    if (mounted) setState(() {});
  }

  void _setSelected(int userId, bool selected, String displayName) {
    if (userId <= 0 || userId == widget.currentUserId) return;
    setState(() {
      if (selected) {
        final fallback = '用户 $userId';
        _selectedUsers[userId] = displayName.trim().isEmpty
            ? fallback
            : displayName.trim();
      } else {
        _selectedUsers.remove(userId);
      }
    });
  }

  Future<void> _createGroup() async {
    final success = await controller.createMultiPersonGroup(
      name: _nameController.text,
      memberIds: _selectedUsers.keys,
    );
    if (!success || !mounted) return;
    Navigator.of(context).pop();
  }
}

class _SelectedUsersBar extends StatelessWidget {
  const _SelectedUsersBar({required this.users, required this.onDeleted});

  final Map<int, String> users;
  final ValueChanged<int> onDeleted;

  @override
  Widget build(BuildContext context) {
    final entries = users.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        scrollDirection: Axis.horizontal,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final entry = entries[index];
          return InputChip(
            label: Text(entry.value),
            onDeleted: () => onDeleted(entry.key),
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }
}

class _ContactSelectTile extends StatelessWidget {
  const _ContactSelectTile({
    required this.contact,
    required this.selected,
    required this.onChanged,
  });

  final ContactProfile contact;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final avatarImage = cachedNetworkImageProvider(contact.avatar);
    return CheckboxListTile(
      value: selected,
      onChanged: (value) => onChanged(value ?? false),
      controlAffinity: ListTileControlAffinity.trailing,
      contentPadding: EdgeInsets.zero,
      secondary: CircleAvatar(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        backgroundImage: avatarImage,
        child: avatarImage == null ? Text(_initial(contact.displayName)) : null,
      ),
      title: Text(
        contact.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          'ID ${contact.userId}',
          if (contact.className.isNotEmpty) contact.className,
          if (contact.schoolName.isNotEmpty) contact.schoolName,
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

String _initial(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.characters.first.toUpperCase();
}
