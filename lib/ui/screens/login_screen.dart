import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/auth_controller.dart';
import '../../state/controller_providers.dart';
import '../../state/storage_providers.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import '../util/confirm_dialog.dart';
import '../widgets/status_banner.dart';

enum _LoginMethod { account, userId, jwt }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _accountController = TextEditingController();
  final _userIdController = TextEditingController();
  final _tokenController = TextEditingController();
  _LoginMethod _method = _LoginMethod.account;

  @override
  void initState() {
    super.initState();
    _accountController.addListener(_handleInputChanged);
    _userIdController.addListener(_handleInputChanged);
    _tokenController.addListener(_handleInputChanged);
  }

  @override
  void dispose() {
    _accountController.removeListener(_handleInputChanged);
    _userIdController.removeListener(_handleInputChanged);
    _tokenController.removeListener(_handleInputChanged);
    _accountController.dispose();
    _userIdController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final backup = ref.watch(chatBackupControllerProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([auth, backup]),
      builder: (context, _) {
        final isBusy =
            auth.authStatus == AuthStatus.signingIn ||
            auth.authStatus == AuthStatus.restoring ||
            backup.isBusy;
        final canSubmit = !isBusy && _currentInput.trim().isNotEmpty;
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: AutofillGroup(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '响应',
                          style: Theme.of(context).textTheme.displaySmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '登录聊天工作台',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        SegmentedButton<_LoginMethod>(
                          segments: const [
                            ButtonSegment(
                              value: _LoginMethod.account,
                              icon: Icon(Icons.alternate_email),
                              label: Text('账号'),
                            ),
                            ButtonSegment(
                              value: _LoginMethod.userId,
                              icon: Icon(Icons.badge_outlined),
                              label: Text('用户ID'),
                            ),
                            ButtonSegment(
                              value: _LoginMethod.jwt,
                              icon: Icon(Icons.key_outlined),
                              label: Text('JWT'),
                            ),
                          ],
                          selected: {_method},
                          onSelectionChanged: isBusy
                              ? null
                              : (selected) {
                                  setState(() => _method = selected.single);
                                },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AnimatedSwitcher(
                          duration: AppDurations.normal,
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: switch (_method) {
                            _LoginMethod.account => _AccountLoginField(
                              key: const ValueKey('account-login'),
                              controller: _accountController,
                              enabled: !isBusy,
                              onSubmitted: _submit,
                            ),
                            _LoginMethod.userId => _UserIdLoginField(
                              key: const ValueKey('user-id-login'),
                              controller: _userIdController,
                              enabled: !isBusy,
                              onSubmitted: _submit,
                            ),
                            _LoginMethod.jwt => _JwtLoginField(
                              key: const ValueKey('jwt-login'),
                              controller: _tokenController,
                              enabled: !isBusy,
                              onSubmitted: _submit,
                            ),
                          },
                        ),
                        if (auth.authError != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          StatusBanner(
                            message: auth.authError!,
                            tone: AppFeedbackTone.error,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        FilledButton.icon(
                          onPressed: canSubmit ? _submit : null,
                          icon: isBusy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.login),
                          label: Text(_submitLabel),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: isBusy ? null : _importBackup,
                          icon: backup.isBusy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.restore_page_outlined),
                          label: Text(
                            backup.isBusy && backup.progressLabel.isNotEmpty
                                ? backup.progressLabel
                                : '从备份恢复聊天记录',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          '备份只恢复本地聊天数据，不包含登录凭据。',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String get _currentInput {
    return switch (_method) {
      _LoginMethod.account => _accountController.text,
      _LoginMethod.userId => _userIdController.text,
      _LoginMethod.jwt => _tokenController.text,
    };
  }

  String get _submitLabel {
    return switch (_method) {
      _LoginMethod.account => '获取 Token 并进入',
      _LoginMethod.userId => '获取 Token 并进入',
      _LoginMethod.jwt => '使用 JWT 进入',
    };
  }

  void _handleInputChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _submit() async {
    final auth = ref.read(authControllerProvider);
    switch (_method) {
      case _LoginMethod.account:
        final account = _accountController.text.trim();
        if (account.isEmpty) return;
        await auth.signInWithAccount(account);
        return;
      case _LoginMethod.userId:
        final userId = _userIdController.text.trim();
        if (userId.isEmpty) return;
        await auth.signInWithUserId(userId);
        return;
      case _LoginMethod.jwt:
        final token = _tokenController.text.trim();
        if (token.isEmpty) return;
        await auth.signIn(token);
        return;
    }
  }

  Future<void> _importBackup() async {
    final backup = ref.read(chatBackupControllerProvider);
    final pending = await backup.pickBackup();
    if (!mounted) return;
    if (pending == null) {
      if (backup.error != null) {
        AppFeedback.error(context, backup.error!);
      }
      return;
    }
    final manifest = pending.inspection.manifest;
    final confirmed = await showConfirmDialog(
      context: context,
      title: '恢复 ${manifest.account.title}',
      message:
          '用户ID ${manifest.account.userId} · ${_formatCount(manifest.messageCount)} 条消息\n'
          '导出时间：${_formatBackupTime(manifest.createdDate)}\n'
          '${manifest.isComplete ? '备份包含完整历史记录' : '备份仅包含已保存的部分记录'}\n\n'
          '恢复后会像普通账号一样进入应用，但备份不包含 JWT，网络功能可能失败。',
      confirmLabel: '恢复并进入',
    );
    if (!confirmed || !mounted) return;
    final result = await backup.importBackup(pending, makeCurrent: true);
    if (!mounted) return;
    if (result == null) {
      AppFeedback.error(context, backup.error ?? '聊天记录恢复失败');
      return;
    }
    await ref
        .read(authControllerProvider)
        .signIn(result.account.jwt, persist: false);
  }
}

String _formatCount(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index += 1) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write(',');
    buffer.write(digits[index]);
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

String _formatBackupTime(DateTime? value) {
  if (value == null) return '未知';
  String two(int number) => number.toString().padLeft(2, '0');
  return '${value.year}-${two(value.month)}-${two(value.day)} '
      '${two(value.hour)}:${two(value.minute)}';
}

class _AccountLoginField extends StatelessWidget {
  const _AccountLoginField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.username],
      decoration: InputDecoration(
        labelText: '账号',
        hintText: 'your_account',
        prefixIcon: const Icon(Icons.alternate_email),
        suffixIcon: _ClearTextButton(controller: controller, enabled: enabled),
      ),
      onSubmitted: (_) => onSubmitted(),
    );
  }
}

class _UserIdLoginField extends StatelessWidget {
  const _UserIdLoginField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      autofillHints: const [AutofillHints.username],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: '用户ID',
        hintText: '123456',
        prefixIcon: const Icon(Icons.badge_outlined),
        suffixIcon: _ClearTextButton(controller: controller, enabled: enabled),
      ),
      onSubmitted: (_) => onSubmitted(),
    );
  }
}

class _JwtLoginField extends StatelessWidget {
  const _JwtLoginField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: 4,
      maxLines: 7,
      enabled: enabled,
      autofillHints: const [AutofillHints.password],
      decoration: InputDecoration(
        labelText: 'JWT令牌',
        prefixIcon: const Icon(Icons.key_outlined),
        suffixIcon: _ClearTextButton(controller: controller, enabled: enabled),
      ),
      onSubmitted: (_) => onSubmitted(),
    );
  }
}

class _ClearTextButton extends StatelessWidget {
  const _ClearTextButton({required this.controller, required this.enabled});

  final TextEditingController controller;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        if (value.text.isEmpty) return const SizedBox.shrink();
        return IconButton(
          tooltip: '清空',
          icon: const Icon(Icons.clear),
          onPressed: enabled ? controller.clear : null,
        );
      },
    );
  }
}
