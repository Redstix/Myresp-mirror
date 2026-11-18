import 'package:flutter/material.dart';

import '../theme/app_dimens.dart';
import '../theme/app_palette.dart';

/// 统一的底部弹窗外壳：拖拽柄 + 标题栏（可选前导 + 关闭）+ 内容，
/// 居中并约束到 [AppLayout.sheetMaxWidth]，自绘圆角表面。
///
/// 配合 [showAppSheet]（传 `showDragHandle: false` + 透明背景）使用，
/// 让 6 个原本各写各的 sheet 拥有一致的柄 / 头部 / 宽度 / 表面圆角。
class AppSheetScaffold extends StatelessWidget {
  const AppSheetScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.leading,
    this.actions,
    this.showClose = true,
    this.maxWidth = AppLayout.sheetMaxWidth,
    this.heightFactor = 0.92,
    this.bodyPadding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      0,
      AppSpacing.lg,
      AppSpacing.lg,
    ),
  });

  /// 标题（已是富文本可传 Widget；纯文本传 String 会被包成 Text）。
  final Object title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget>? actions;
  final bool showClose;
  final double maxWidth;
  final double heightFactor;
  final EdgeInsetsGeometry bodyPadding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * heightFactor;

    final titleWidget = title is Widget
        ? title as Widget
        : Text(
            title.toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          );

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
          child: Material(
            color: palette.sheetSurface,
            surfaceTintColor: Colors.transparent,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AppRadii.xl),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _SheetHandle(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      if (leading != null) ...[
                        leading!,
                        const SizedBox(width: AppSpacing.md),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            titleWidget,
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      ...?actions,
                      if (showClose)
                        IconButton(
                          tooltip: '关闭',
                          icon: const Icon(Icons.close),
                          iconSize: AppIconSize.lg,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                    ],
                  ),
                ),
                Flexible(
                  child: Padding(padding: bodyPadding, child: child),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
      ),
    );
  }
}

/// 以统一参数打开 [AppSheetScaffold] 风格的底部弹窗。
///
/// 关闭内置拖拽柄与背景（由 [AppSheetScaffold] 自绘），并允许内容撑高
/// （`isScrollControlled`）。
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useSafeArea = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: useSafeArea,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: builder,
  );
}
