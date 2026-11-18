import 'package:flutter/material.dart';

import '../../data/read_receipts.dart';
import '../theme/app_dimens.dart';

class MessageMeta extends StatelessWidget {
  const MessageMeta({
    super.key,
    required this.text,
    required this.foreground,
    this.receipt,
    this.onReceiptTap,
  });

  final String text;
  final Color foreground;
  final MessageReadReceipt? receipt;
  final ValueChanged<MessageReadReceipt>? onReceiptTap;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: foreground.withValues(alpha: AppOpacity.secondary),
    );
    final receipt = this.receipt;
    if (receipt == null) {
      return Text(text, style: style);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, style: style),
        const SizedBox(width: AppSpacing.xs + AppSpacing.xxs),
        _ReadReceiptBadge(
          receipt: receipt,
          foreground: foreground,
          onTap: onReceiptTap == null ? null : () => onReceiptTap!(receipt),
        ),
      ],
    );
  }
}

class _ReadReceiptBadge extends StatelessWidget {
  const _ReadReceiptBadge({
    required this.receipt,
    required this.foreground,
    this.onTap,
  });

  final MessageReadReceipt receipt;
  final Color foreground;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = foreground.withValues(
      alpha: receipt.hasAnyRead ? AppOpacity.strong : AppOpacity.hint,
    );
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(_icon(), size: AppIconSize.xs, color: color),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          _label(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: receipt.hasAnyRead ? FontWeight.w600 : null,
          ),
        ),
      ],
    );
    return Semantics(
      label: _semanticLabel(),
      button: onTap != null,
      child: onTap == null
          ? content
          : Tooltip(
              message: '查看已读状态',
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxs,
                    vertical: 1,
                  ),
                  child: content,
                ),
              ),
            ),
    );
  }

  IconData _icon() {
    return receipt.hasAnyRead ? Icons.done_all : Icons.done;
  }

  String _label() {
    return switch (receipt.kind) {
      MessageReadReceiptKind.single => receipt.read ? '已读' : '未读',
      MessageReadReceiptKind.group =>
        receipt.allRead
            ? '全员已读'
            : receipt.readCount > 0
            ? '已读 ${receipt.readCount}'
            : '未读',
    };
  }

  String _semanticLabel() {
    return switch (receipt.kind) {
      MessageReadReceiptKind.single => receipt.read ? '单聊消息已读' : '单聊消息未读',
      MessageReadReceiptKind.group =>
        receipt.allRead
            ? '群聊消息全员已读'
            : '群聊消息${receipt.readCount}人已读，${receipt.unreadCount}人未读',
    };
  }
}
