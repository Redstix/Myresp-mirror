import 'package:flutter/material.dart';

import '../theme/app_dimens.dart';

enum AppFeedbackTone { info, success, error }

abstract final class AppFeedback {
  const AppFeedback._();

  static void info(
    BuildContext context,
    String message, {
    Duration duration = const Duration(milliseconds: 1500),
  }) {
    show(
      context,
      message: message,
      tone: AppFeedbackTone.info,
      duration: duration,
    );
  }

  static void success(
    BuildContext context,
    String message, {
    Duration duration = const Duration(milliseconds: 1500),
  }) {
    show(
      context,
      message: message,
      tone: AppFeedbackTone.success,
      duration: duration,
    );
  }

  static void error(
    BuildContext context,
    String message, {
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    show(
      context,
      message: message,
      tone: AppFeedbackTone.error,
      duration: duration,
    );
  }

  static void show(
    BuildContext context, {
    required String message,
    AppFeedbackTone tone = AppFeedbackTone.info,
    Duration duration = const Duration(milliseconds: 1500),
  }) {
    final normalized = message.trim();
    if (normalized.isEmpty) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger?.mounted != true) return;

    messenger!
      ..hideCurrentSnackBar(reason: SnackBarClosedReason.hide)
      ..showSnackBar(_snackBar(context, normalized, tone, duration));
  }

  static SnackBar _snackBar(
    BuildContext context,
    String message,
    AppFeedbackTone tone,
    Duration duration,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppFeedbackColors.fromScheme(scheme, tone);

    return SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: duration,
      elevation: 3,
      showCloseIcon: true,
      closeIconColor: colors.foreground,
      backgroundColor: colors.background,
      dismissDirection: DismissDirection.horizontal,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        side: BorderSide(color: colors.outline),
      ),
      content: Row(
        children: [
          Icon(colors.icon, size: 20, color: colors.foreground),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AppFeedbackColors {
  const AppFeedbackColors({
    required this.background,
    required this.foreground,
    required this.outline,
    required this.icon,
  });

  final Color background;
  final Color foreground;
  final Color outline;
  final IconData icon;

  factory AppFeedbackColors.fromScheme(
    ColorScheme scheme,
    AppFeedbackTone tone,
  ) {
    return switch (tone) {
      AppFeedbackTone.info => AppFeedbackColors(
        background: scheme.inverseSurface,
        foreground: scheme.onInverseSurface,
        outline: Colors.transparent,
        icon: Icons.info_outline,
      ),
      AppFeedbackTone.success => AppFeedbackColors(
        background: scheme.primaryContainer,
        foreground: scheme.onPrimaryContainer,
        outline: scheme.primary.withValues(alpha: 0.18),
        icon: Icons.check_circle_outline,
      ),
      AppFeedbackTone.error => AppFeedbackColors(
        background: scheme.errorContainer,
        foreground: scheme.onErrorContainer,
        outline: scheme.error.withValues(alpha: 0.22),
        icon: Icons.error_outline,
      ),
    };
  }
}
