import 'package:flutter/material.dart';

import '../theme/app_dimens.dart';
import '../theme/app_palette.dart';

/// 单个骨架占位块（圆角矩形），颜色取自 `palette.skeletonBase`。
///
/// 通常放在 [Shimmer] 子树内，由 [Shimmer] 统一扫动高光。
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height = 12,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
  });

  const AppSkeleton.circle({super.key, required double size})
    : width = size,
      height = size,
      borderRadius = null,
      shape = BoxShape.circle;

  final double? width;
  final double height;
  final BorderRadius? borderRadius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.palette.skeletonBase,
        shape: shape,
        borderRadius: shape == BoxShape.circle
            ? null
            : (borderRadius ?? BorderRadius.circular(AppRadii.sm)),
      ),
    );
  }
}

/// 在子树上扫动一束高光，营造加载中的 shimmer 效果。
///
/// 子树里的 [AppSkeleton] 用 base 色绘制，本组件用 srcATop 把流动渐变
/// 叠加上去（base→highlight→base），形成扫光。
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                palette.skeletonBase,
                palette.skeletonHighlight,
                palette.skeletonBase,
              ],
              stops: const [0.35, 0.5, 0.65],
              transform: _SlideGradient(_controller.value, bounds.width),
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.progress, this.width);

  final double progress;
  final double width;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    // 从左侧 -width 扫到右侧 +width。
    final dx = width * (progress * 2 - 1);
    return Matrix4.translationValues(dx, 0, 0);
  }
}

/// 会话列表加载骨架。
class ThreadListSkeleton extends StatelessWidget {
  const ThreadListSkeleton({super.key, this.itemCount = 8});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        itemCount: itemCount,
        itemBuilder: (context, index) => const _ThreadRowSkeleton(),
      ),
    );
  }
}

class _ThreadRowSkeleton extends StatelessWidget {
  const _ThreadRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + AppSpacing.xxs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const AppSkeleton.circle(size: AppLayout.avatarXl),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                AppSkeleton(width: 140, height: 13),
                SizedBox(height: AppSpacing.sm),
                AppSkeleton(width: 220, height: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 消息列表加载骨架（左右交替的气泡占位）。
class MessageListSkeleton extends StatelessWidget {
  const MessageListSkeleton({super.key, this.itemCount = 9});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    // 伪随机但确定的宽度序列，避免每帧抖动。
    const widths = [220.0, 160.0, 250.0, 120.0, 200.0, 180.0, 240.0, 140.0, 210.0];
    return Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.lg,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          final mine = index.isOdd;
          return Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: AppSkeleton(
                width: widths[index % widths.length],
                height: 40,
                borderRadius: BorderRadius.circular(AppRadii.bubble),
              ),
            ),
          );
        },
      ),
    );
  }
}
