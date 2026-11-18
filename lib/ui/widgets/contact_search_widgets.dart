import 'package:flutter/material.dart';

import '../../data/contact_tools_models.dart';
import '../../state/contact_search_controller.dart';
import '../theme/app_dimens.dart';
import 'app_empty_state.dart';

class ContactSearchBar extends StatefulWidget {
  const ContactSearchBar({
    super.key,
    required this.controller,
    required this.onSearch,
    this.labelText = '用户 ID / 姓名',
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
  });

  final ContactSearchController controller;
  final ValueChanged<String> onSearch;
  final String labelText;
  final EdgeInsetsGeometry padding;

  @override
  State<ContactSearchBar> createState() => _ContactSearchBarState();
}

class _ContactSearchBarState extends State<ContactSearchBar> {
  final _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loading = widget.controller.isInitialLoading;
    return Padding(
      padding: widget.padding,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: widget.labelText,
              ),
              onSubmitted: loading ? null : (_) => _search(),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          FilledButton.icon(
            onPressed: loading ? null : _search,
            icon: loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            label: const Text('搜索'),
          ),
        ],
      ),
    );
  }

  void _search() {
    final query = _textController.text.trim();
    if (query.isEmpty || widget.controller.isInitialLoading) return;
    widget.onSearch(query);
  }
}

class ContactSearchResultsView extends StatelessWidget {
  const ContactSearchResultsView({
    super.key,
    required this.controller,
    required this.itemBuilder,
    required this.initialTitle,
    required this.emptyTitle,
    this.initialIcon = Icons.person_search_outlined,
    this.emptyIcon = Icons.search_off,
  });

  final ContactSearchController controller;
  final Widget Function(BuildContext context, ContactSearchResult result)
  itemBuilder;
  final String initialTitle;
  final String emptyTitle;
  final IconData initialIcon;
  final IconData emptyIcon;

  @override
  Widget build(BuildContext context) {
    final results = controller.results;
    if (controller.isInitialLoading && results.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!controller.hasSearched) {
      return AppEmptyState(
        icon: initialIcon,
        title: initialTitle,
        compact: true,
      );
    }
    if (results.isEmpty) {
      return AppEmptyState(icon: emptyIcon, title: emptyTitle, compact: true);
    }

    final showFooter = controller.hasNext || controller.isLoadingMore;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      itemCount: results.length + 1 + (showFooter ? 1 : 0),
      separatorBuilder: (_, index) {
        if (index == 0 || index > results.length) {
          return const SizedBox(height: AppSpacing.sm);
        }
        return const Divider(height: 1);
      },
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              '搜索结果 ${controller.totalElements}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        if (index <= results.length) {
          return itemBuilder(context, results[index - 1]);
        }
        return Center(
          child: controller.isLoadingMore
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.sm),
                  child: SizedBox.square(
                    dimension: AppIconSize.md,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : OutlinedButton.icon(
                  onPressed: controller.loadNextPage,
                  icon: const Icon(Icons.expand_more),
                  label: const Text('加载更多'),
                ),
        );
      },
    );
  }
}

class ContactSearchUserTile extends StatelessWidget {
  const ContactSearchUserTile({
    super.key,
    required this.result,
    required this.trailing,
    this.onTap,
    this.enabled = true,
  });

  final ContactSearchResult result;
  final Widget trailing;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      enabled: enabled,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      leading: CircleAvatar(
        backgroundColor: scheme.secondaryContainer,
        foregroundColor: scheme.onSecondaryContainer,
        child: Text(_initial(result.displayName)),
      ),
      title: Text(
        result.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        ['ID ${result.id}', ...result.details].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing,
    );
  }
}

String _initial(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.characters.first.toUpperCase();
}
