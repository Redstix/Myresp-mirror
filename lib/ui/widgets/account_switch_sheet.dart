import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/session_store.dart';
import '../../state/app_controller_provider.dart';
import '../../state/auth_controller.dart';
import '../../state/controller_providers.dart';
import '../media/cached_image_provider.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import 'status_banner.dart';

enum _AccountLoginMethod { account, userId, jwt }

Future<void> showAccountSwitchSheet({required BuildContext context}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => const AccountSwitchSheet(),
  );
}

class AccountSwitchSheet extends ConsumerStatefulWidget {
  const AccountSwitchSheet({super.key});

  @override
  ConsumerState<AccountSwitchSheet> createState() => _AccountSwitchSheetState();
}

class _AccountSwitchSheetState extends ConsumerState<AccountSwitchSheet> {
  final _accountController = TextEditingController();
  final _userIdController = TextEditingController();
  final _jwtController = TextEditingController();
  var _method = _AccountLoginMethod.account;
  var _showAddForm = false;

  AuthController get _auth => ref.read(authControllerProvider);
  int get _currentUserId => ref.read(appControllerProvider).currentUserId;

  @override
  void initState() {
    super.initState();
    _accountController.addListener(_handleInputChanged);
    _userIdController.addListener(_handleInputChanged);
    _jwtController.addListener(_handleInputChanged);
  }

  @override
  void dispose() {
    _accountController.removeListener(_handleInputChanged);
    _userIdController.removeListener(_handleInputChanged);
    _jwtController.removeListener(_handleInputChanged);
    _accountController.dispose();
    _userIdController.dispose();
    _jwtController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final busy =
            auth.authStatus == AuthStatus.restoring ||
            auth.authStatus == AuthStatus.signingIn;
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '切换账号',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (busy)
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ..._accountTiles(context, busy),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => setState(() => _showAddForm = !_showAddForm),
                    icon: Icon(_showAddForm ? Icons.expand_less : Icons.add),
                    label: Text(_showAddForm ? '收起添加账号' : '添加账号'),
                  ),
                  AnimatedSwitcher(
                    duration: AppDurations.normal,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: _showAddForm
                        ? _buildAddForm(context, busy)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _accountTiles(BuildContext context, bool busy) {
    final accounts = _auth.savedAccounts;
    if (accounts.isEmpty) {
      return [
        Text(
          '当前没有已保存账号',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ];
    }

    final currentUserId = _currentUserId;
    return [
      for (final account in accounts)
        _AccountTile(
          account: account,
          active: account.userId == currentUserId,
          enabled: !busy,
          onTap: () => _switchAccount(account),
        ),
    ];
  }

  Widget _buildAddForm(BuildContext context, bool busy) {
    final canSubmit = !busy && _currentInput.trim().isNotEmpty;
    return Padding(
      key: const ValueKey('add-account-form'),
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<_AccountLoginMethod>(
            segments: const [
              ButtonSegment(
                value: _AccountLoginMethod.account,
                icon: Icon(Icons.alternate_email),
                label: Text('账号'),
              ),
              ButtonSegment(
                value: _AccountLoginMethod.userId,
                icon: Icon(Icons.badge_outlined),
                label: Text('用户ID'),
              ),
              ButtonSegment(
                value: _AccountLoginMethod.jwt,
                icon: Icon(Icons.key_outlined),
                label: Text('JWT'),
              ),
            ],
            selected: {_method},
            onSelectionChanged: busy
                ? null
                : (selected) => setState(() => _method = selected.single),
          ),
          const SizedBox(height: AppSpacing.md),
          switch (_method) {
            _AccountLoginMethod.account => _AddAccountTextField(
              key: const ValueKey('switch-account-login'),
              controller: _accountController,
              enabled: !busy,
              labelText: '账号',
              hintText: 'your_account',
              icon: Icons.alternate_email,
              onSubmitted: _submitAddAccount,
            ),
            _AccountLoginMethod.userId => _AddAccountTextField(
              key: const ValueKey('switch-user-id-login'),
              controller: _userIdController,
              enabled: !busy,
              labelText: '用户ID',
              hintText: '123456',
              icon: Icons.badge_outlined,
              keyboardType: TextInputType.number,
              onSubmitted: _submitAddAccount,
            ),
            _AccountLoginMethod.jwt => _AddAccountTextField(
              key: const ValueKey('switch-jwt-login'),
              controller: _jwtController,
              enabled: !busy,
              labelText: 'JWT令牌',
              hintText: 'eyABC123...',
              icon: Icons.key_outlined,
              obscureText: true,
              onSubmitted: _submitAddAccount,
            ),
          },
          if (_auth.authError != null) ...[
            const SizedBox(height: AppSpacing.md),
            StatusBanner(
              message: _auth.authError!,
              tone: AppFeedbackTone.error,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: canSubmit ? _submitAddAccount : null,
            icon: const Icon(Icons.login),
            label: const Text('添加并切换'),
          ),
        ],
      ),
    );
  }

  String get _currentInput {
    return switch (_method) {
      _AccountLoginMethod.account => _accountController.text,
      _AccountLoginMethod.userId => _userIdController.text,
      _AccountLoginMethod.jwt => _jwtController.text,
    };
  }

  void _handleInputChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _switchAccount(SavedAccount account) async {
    if (account.userId == _currentUserId) return;
    final ok = await _auth.switchAccount(account.userId);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      return;
    }
    AppFeedback.error(context, _auth.authError ?? '账号切换失败');
  }

  Future<void> _submitAddAccount() async {
    final input = _currentInput.trim();
    if (input.isEmpty) return;

    final auth = _auth;
    switch (_method) {
      case _AccountLoginMethod.account:
        await auth.signInWithAccount(input);
      case _AccountLoginMethod.userId:
        await auth.signInWithUserId(input);
      case _AccountLoginMethod.jwt:
        await auth.signIn(input);
    }
    if (!mounted) return;
    if (auth.authError == null && auth.isSignedIn) {
      Navigator.of(context).pop();
    }
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.account,
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  final SavedAccount account;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final avatarImage = cachedNetworkImageProvider(account.avatarUrl);
    return ListTile(
      enabled: enabled,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: active
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest,
        foregroundColor: active
            ? scheme.onPrimaryContainer
            : scheme.onSurfaceVariant,
        backgroundImage: avatarImage,
        child: avatarImage == null
            ? Text(
                _initial(account.title),
                style: const TextStyle(fontWeight: FontWeight.w700),
              )
            : null,
      ),
      title: Text(account.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        account.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: active
          ? const Icon(Icons.check_circle)
          : const Icon(Icons.swap_horiz),
      onTap: active || !enabled ? null : onTap,
    );
  }

  String _initial(String value) {
    final text = value.trim();
    if (text.isEmpty) return '账';
    return String.fromCharCode(text.runes.first);
  }
}

class _AddAccountTextField extends StatelessWidget {
  const _AddAccountTextField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.labelText,
    required this.hintText,
    required this.icon,
    required this.onSubmitted,
    this.keyboardType,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final bool enabled;
  final String labelText;
  final String hintText;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      obscureText: obscureText,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        prefixIcon: Icon(icon),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: '清空',
                onPressed: enabled ? controller.clear : null,
                icon: const Icon(Icons.close),
              ),
      ),
      onSubmitted: (_) => onSubmitted(),
    );
  }
}
