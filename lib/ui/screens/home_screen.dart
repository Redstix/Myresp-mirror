import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../../state/app_controller_provider.dart';
import '../../state/bootstrap_controller.dart';
import '../../state/controller_providers.dart';
import '../media/cached_image_provider.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import '../util/confirm_dialog.dart';
import '../widgets/account_switch_sheet.dart';
import '../widgets/app_skeleton.dart';
import '../widgets/cache_settings_sheet.dart';
import '../widgets/chat_detail.dart';
import '../widgets/contact_tools_sheet.dart';
import '../widgets/status_banner.dart';
import '../widgets/thread_list.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _mobileChatOpen = false;

  late final AppController _coordinator;
  late final BootstrapController _bootstrap;

  // 侧栏只随启动数据与选中会话变化重建——刻意不监听协调器的聚合通知，
  // 从而不被会话消息流 / 上传进度等高频通知波及（消除原全屏重建）。
  late final Listenable _panelListenable;

  @override
  void initState() {
    super.initState();
    _coordinator = ref.read(appControllerProvider);
    _bootstrap = ref.read(bootstrapControllerProvider);
    _panelListenable = Listenable.merge([
      _bootstrap,
      _coordinator.selectionListenable,
    ]);
  }

  void _refresh() => _coordinator.loadBootstrap(cacheFirst: false);

  Future<void> _signOut() => ref.read(authControllerProvider).signOut();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sizeClass = WindowSizeClass.of(constraints.maxWidth);
        return ListenableBuilder(
          listenable: _panelListenable,
          builder: (context, _) =>
              _buildBody(context, sizeClass, constraints.maxWidth),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, WindowSizeClass sizeClass, double width) {
    if (_bootstrap.bootstrapStatus == LoadStatus.loading &&
        _bootstrap.threads.isEmpty) {
      return const Scaffold(body: SafeArea(child: ThreadListSkeleton()));
    }

    if (sizeClass.isTwoPane) return _buildTwoPane(context, width);
    if (sizeClass.hasRail) return _buildRailSinglePane(context);
    return _buildCompact(context);
  }

  // --- compact（手机）：顶部账号头 + 列表 ↔ 聊天单栏切换 ---
  Widget _buildCompact(BuildContext context) {
    return _SinglePaneSwitcher(
      mobileChatOpen: _mobileChatOpen,
      selectedThread: _coordinator.selectedThread,
      onCloseChat: () => setState(() => _mobileChatOpen = false),
      panel: _buildSidePanel(
        context,
        showSelection: false,
        showAccountHeader: true,
        onSelected: _selectAndOpenChat,
      ),
    );
  }

  // --- medium（小平板）：左侧导航栏 + 列表 ↔ 聊天单栏切换 ---
  Widget _buildRailSinglePane(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _HomeRail(
            bootstrap: _bootstrap,
            onRefresh: _refresh,
            onSignOut: _signOut,
          ),
          Expanded(
            child: _SinglePaneSwitcher(
              mobileChatOpen: _mobileChatOpen,
              selectedThread: _coordinator.selectedThread,
              onCloseChat: () => setState(() => _mobileChatOpen = false),
              panel: _buildSidePanel(
                context,
                showSelection: false,
                showAccountHeader: false,
                onSelected: _selectAndOpenChat,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- expanded / large（平板横屏 / 桌面）：导航栏 + 列表 + 聊天双栏 ---
  Widget _buildTwoPane(BuildContext context, double width) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Row(
        children: [
          _HomeRail(
            bootstrap: _bootstrap,
            onRefresh: _refresh,
            onSignOut: _signOut,
          ),
          SizedBox(
            width: AppLayout.sidePanelWidth(width - _HomeRail.width),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(
                  right: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
              child: _buildSidePanel(
                context,
                showSelection: true,
                showAccountHeader: false,
                onSelected: (thread) => _coordinator.selectThread(thread),
              ),
            ),
          ),
          const Expanded(child: ChatDetail()),
        ],
      ),
    );
  }

  void _selectAndOpenChat(ChatThread thread) {
    _coordinator.selectThread(thread);
    setState(() => _mobileChatOpen = true);
  }

  Widget _buildSidePanel(
    BuildContext context, {
    required bool showSelection,
    required bool showAccountHeader,
    required ValueChanged<ChatThread> onSelected,
  }) {
    return SafeArea(
      child: Column(
        children: [
          if (showAccountHeader) ...[
            _AccountHeader(
              bootstrap: _bootstrap,
              onRefresh: _refresh,
              onSignOut: _signOut,
            ),
            const Divider(height: 0),
          ],
          if (_bootstrap.bootstrapError != null)
            StatusBanner(
              message: _bootstrap.bootstrapError!,
              tone: AppFeedbackTone.error,
            ),
          Expanded(
            child: ThreadList(
              threads: _bootstrap.threads,
              selected: _coordinator.selectedThread,
              contactDirectory: _bootstrap.contactDirectory,
              currentUserId: _coordinator.currentUserId,
              showSelection: showSelection,
              onSelected: onSelected,
            ),
          ),
        ],
      ),
    );
  }
}

/// 列表 ↔ 聊天的单栏切换（compact 与 medium 共用），含返回手势处理。
class _SinglePaneSwitcher extends StatelessWidget {
  const _SinglePaneSwitcher({
    required this.mobileChatOpen,
    required this.selectedThread,
    required this.onCloseChat,
    required this.panel,
  });

  final bool mobileChatOpen;
  final ChatThread? selectedThread;
  final VoidCallback onCloseChat;
  final Widget panel;

  @override
  Widget build(BuildContext context) {
    final showChat = mobileChatOpen && selectedThread != null;
    final child = showChat
        ? ChatDetail(key: const ValueKey('mobile-chat'), onBack: onCloseChat)
        : KeyedSubtree(
            key: const ValueKey('mobile-threads'),
            child: panel,
          );
    return PopScope<void>(
      canPop: !showChat,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && showChat) onCloseChat();
      },
      child: Scaffold(
        body: AnimatedSwitcher(
          duration: AppDurations.slow,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: _transition,
          child: child,
        ),
      ),
    );
  }

  Widget _transition(Widget child, Animation<double> animation) {
    final isChat = child.key == const ValueKey('mobile-chat');
    final begin = Offset(isChat ? 0.08 : -0.06, 0);
    final slide = Tween<Offset>(begin: begin, end: Offset.zero).animate(
      CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(position: slide, child: child),
    );
  }
}

/// 宽屏一等公民式纵向操作栏：账号头像 + 快捷动作（联系人 / 刷新 / 存储）+ 更多菜单。
class _HomeRail extends StatelessWidget {
  const _HomeRail({
    required this.bootstrap,
    required this.onRefresh,
    required this.onSignOut,
  });

  static const double width = 72;

  final BootstrapController bootstrap;
  final VoidCallback onRefresh;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final user = bootstrap.currentUser;
    final avatarImage = cachedNetworkImageProvider(user?.avatar ?? '');
    final refreshing = bootstrap.bootstrapStatus == LoadStatus.loading;

    return Material(
      color: scheme.surfaceContainerHigh,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.md),
              Tooltip(
                message: user?.displayName ?? '账号',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => showAccountSwitchSheet(context: context),
                  child: CircleAvatar(
                    radius: AppLayout.avatarMd / 2,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    backgroundImage: avatarImage,
                    child: avatarImage != null
                        ? null
                        : Text(
                            _initial(user?.displayName),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _RailAction(
                icon: Icons.group_add_outlined,
                tooltip: '联系人管理',
                onTap: () => showContactToolsSheet(context: context),
              ),
              _RailAction(
                icon: Icons.sync,
                tooltip: '刷新数据',
                busy: refreshing,
                onTap: onRefresh,
              ),
              _RailAction(
                icon: Icons.storage_outlined,
                tooltip: '存储与缓存',
                onTap: () => showCacheSettingsSheet(context: context),
              ),
              const Spacer(),
              _AccountMenuButton(onRefresh: onRefresh, onSignOut: onSignOut),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailAction extends StatelessWidget {
  const _RailAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: busy
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: SizedBox.square(
                dimension: AppIconSize.sm,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : IconButton(
              tooltip: tooltip,
              icon: Icon(icon),
              iconSize: AppIconSize.lg,
              onPressed: onTap,
            ),
    );
  }
}

enum _AccountAction { switchAccount, contactTools, refresh, clearCache, signOut }

/// 账号 / 操作总入口菜单（tooltip「更多」），compact 头部与宽屏导航栏共用，
/// 保证任一布局下都有且仅有一个统一的「更多」菜单。
class _AccountMenuButton extends StatelessWidget {
  const _AccountMenuButton({required this.onRefresh, required this.onSignOut});

  final VoidCallback onRefresh;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_AccountAction>(
      tooltip: '更多',
      icon: const Icon(Icons.more_vert),
      onSelected: (action) => _handleAccountAction(
        context,
        action,
        onRefresh: onRefresh,
        onSignOut: onSignOut,
      ),
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: _AccountAction.switchAccount,
          child: _MenuRow(icon: Icons.switch_account, label: '切换账号'),
        ),
        PopupMenuItem(
          value: _AccountAction.contactTools,
          child: _MenuRow(icon: Icons.group_add_outlined, label: '联系人管理'),
        ),
        PopupMenuItem(
          value: _AccountAction.refresh,
          child: _MenuRow(icon: Icons.sync, label: '刷新数据'),
        ),
        PopupMenuItem(
          value: _AccountAction.clearCache,
          child: _MenuRow(icon: Icons.storage_outlined, label: '存储与缓存'),
        ),
        PopupMenuItem(
          value: _AccountAction.signOut,
          child: _MenuRow(icon: Icons.logout, label: '退出登录'),
        ),
      ],
    );
  }
}

void _handleAccountAction(
  BuildContext context,
  _AccountAction action, {
  required VoidCallback onRefresh,
  required Future<void> Function() onSignOut,
}) {
  switch (action) {
    case _AccountAction.switchAccount:
      showAccountSwitchSheet(context: context);
    case _AccountAction.contactTools:
      showContactToolsSheet(context: context);
    case _AccountAction.refresh:
      onRefresh();
    case _AccountAction.clearCache:
      showCacheSettingsSheet(context: context);
    case _AccountAction.signOut:
      _confirmSignOut(context, onSignOut);
  }
}

Future<void> _confirmSignOut(
  BuildContext context,
  Future<void> Function() onSignOut,
) async {
  final confirmed = await showConfirmDialog(
    context: context,
    title: '退出登录',
    message: '退出后需要重新登录，确定退出吗？',
    confirmLabel: '退出',
    destructive: true,
  );
  if (confirmed) await onSignOut();
}

String _initial(String? value) {
  final text = value?.trim();
  if (text == null || text.isEmpty) return '响';
  return String.fromCharCode(text.runes.first);
}

class _AccountHeader extends StatelessWidget {
  const _AccountHeader({
    required this.bootstrap,
    required this.onRefresh,
    required this.onSignOut,
  });

  final BootstrapController bootstrap;
  final VoidCallback onRefresh;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final user = bootstrap.currentUser;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final refreshing = bootstrap.bootstrapStatus == LoadStatus.loading;
    final avatarImage = cachedNetworkImageProvider(user?.avatar ?? '');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: AppLayout.avatarMd / 2,
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            backgroundImage: avatarImage,
            child: avatarImage != null
                ? null
                : Text(
                    _initial(user?.displayName),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.displayName ?? '响应',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  user?.schoolName ?? '跨平台聊天工作台',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (refreshing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: SizedBox.square(
                dimension: AppIconSize.sm,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          _AccountMenuButton(onRefresh: onRefresh, onSignOut: onSignOut),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppIconSize.md),
        const SizedBox(width: AppSpacing.md),
        Text(label),
      ],
    );
  }
}
