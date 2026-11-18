import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class AdaptiveScrollbar extends StatelessWidget {
  const AdaptiveScrollbar({
    super.key,
    required this.child,
    this.controller,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final ScrollController? controller;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (!_usesPointerScrollbar) return child;
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(
        controller: controller,
        interactive: controller != null,
        radius: const Radius.circular(999),
        child: padding == EdgeInsets.zero
            ? child
            : Padding(padding: padding, child: child),
      ),
    );
  }

  bool get _usesPointerScrollbar {
    if (kIsWeb) return true;
    return switch (defaultTargetPlatform) {
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => true,
      _ => false,
    };
  }
}
