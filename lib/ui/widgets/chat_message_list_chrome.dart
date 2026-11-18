import 'package:flutter/material.dart';

import '../theme/app_dimens.dart';
import '../theme/app_palette.dart';
import '../util/app_time.dart';
import 'app_empty_state.dart';

class EmptyChatState extends StatelessWidget {
  const EmptyChatState({super.key});

  @override
  Widget build(BuildContext context) {
    return const ChatWallpaper(
      child: AppEmptyState(
        icon: Icons.chat_bubble_outline,
        title: '选择一个会话',
        subtitle: '从左侧会话列表开始聊天',
      ),
    );
  }
}

/// 聊天区背景：特征底色 + 低调的点阵图案（WhatsApp/Telegram 风墙纸）。
class ChatWallpaper extends StatelessWidget {
  const ChatWallpaper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(color: palette.chatBackground),
      child: CustomPaint(
        painter: _WallpaperPainter(color: palette.chatPattern),
        child: child,
      ),
    );
  }
}

class _WallpaperPainter extends CustomPainter {
  _WallpaperPainter({required this.color});

  final Color color;

  static const double _step = 56;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    var row = 0;
    for (double y = 0; y < size.height + _step; y += _step) {
      final offsetX = row.isEven ? 0.0 : _step / 2;
      for (double x = 0; x < size.width + _step; x += _step) {
        canvas.drawCircle(Offset(x + offsetX, y), 2.2, paint);
      }
      row += 1;
    }
  }

  @override
  bool shouldRepaint(_WallpaperPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 列表顶部的历史加载状态：加载中显示进度，到顶显示提示，否则占位。
class ChatHistoryHeader extends StatelessWidget {
  const ChatHistoryHeader({
    super.key,
    required this.loading,
    required this.reachedStart,
  });

  final bool loading;
  final bool reachedStart;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: SizedBox.square(
            dimension: AppIconSize.sm,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (reachedStart) {
      final scheme = Theme.of(context).colorScheme;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: Text(
            '没有更早的消息了',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }
    return const SizedBox(height: AppSpacing.sm);
  }
}

class JumpToLatestButton extends StatelessWidget {
  const JumpToLatestButton({
    super.key,
    required this.onPressed,
    required this.newMessagesCount,
  });

  final VoidCallback onPressed;
  final int newMessagesCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasNewMessages = newMessagesCount > 0;
    final label = newMessagesCount > 99 ? '99+ 条新消息' : '$newMessagesCount 条新消息';
    return Material(
      elevation: AppElevation.level3,
      color: scheme.primary,
      shape: hasNewMessages ? const StadiumBorder() : const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: hasNewMessages
          ? InkWell(
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.keyboard_arrow_down, color: scheme.onPrimary),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : IconButton(
              tooltip: '回到最新消息',
              onPressed: onPressed,
              color: scheme.onPrimary,
              icon: const Icon(Icons.keyboard_arrow_down),
            ),
    );
  }
}

class ChatDateSeparator extends StatelessWidget {
  const ChatDateSeparator({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.dateChip,
            borderRadius: BorderRadius.circular(AppRadii.md),
            boxShadow: [
              BoxShadow(
                color: palette.bubbleShadow,
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: Text(
              formatDateHeader(date),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.onDateChip,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChatUnreadSeparator extends StatelessWidget {
  const ChatUnreadSeparator({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final label = count > 99 ? '99+ 条未读消息' : '$count 条未读消息';
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: palette.unreadSeparator,
            shape: const StadiumBorder(),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.mark_chat_unread_outlined,
                  size: AppIconSize.xs,
                  color: palette.onUnreadSeparator,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: palette.onUnreadSeparator,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyMessageList extends StatelessWidget {
  const EmptyMessageList({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.chat_outlined,
      title: '暂无消息',
      compact: true,
    );
  }
}
