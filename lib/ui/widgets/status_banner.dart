import 'package:flutter/material.dart';

import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';

/// 顶部状态横幅。
///
/// 支持关闭：点击关闭后本地隐藏（带收起动画），出现**新内容**（文本变化）时
/// 自动恢复显示，因此无需侵入上层状态即可让错误提示可被消除。
/// [onDismiss] 为可选的额外回调，用于在关闭时同步清理上层状态。
class StatusBanner extends StatefulWidget {
  const StatusBanner({
    super.key,
    required this.message,
    this.tone = AppFeedbackTone.info,
    this.onDismiss,
  });

  final String message;
  final AppFeedbackTone tone;
  final VoidCallback? onDismiss;

  @override
  State<StatusBanner> createState() => _StatusBannerState();
}

class _StatusBannerState extends State<StatusBanner> {
  bool _dismissed = false;

  @override
  void didUpdateWidget(StatusBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) {
      _dismissed = false;
    }
  }

  void _handleDismiss() {
    setState(() => _dismissed = true);
    widget.onDismiss?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppFeedbackColors.fromScheme(scheme, widget.tone);

    return AnimatedSize(
      duration: AppDurations.fast,
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: _dismissed
          ? const SizedBox(width: double.infinity)
          : Container(
              margin: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.xs,
                AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: colors.outline),
              ),
              child: Row(
                children: [
                  Icon(colors.icon, color: colors.foreground, size: 18),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      widget.message,
                      style: TextStyle(color: colors.foreground),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  IconButton(
                    tooltip: '关闭',
                    icon: const Icon(Icons.close, size: 18),
                    color: colors.foreground,
                    visualDensity: VisualDensity.compact,
                    onPressed: _handleDismiss,
                  ),
                ],
              ),
            ),
    );
  }
}
