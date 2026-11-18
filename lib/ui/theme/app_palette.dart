import 'package:flutter/material.dart';

/// IM 专属语义色——ColorScheme 无法直接表达的部分（气泡、聊天背景、日期 chip 等）。
///
/// 通过 [ThemeExtension] 注入主题，业务侧统一用 `context.palette` 取用，
/// 这些颜色从 Material You 的 [ColorScheme] 派生，保证聊天背景、气泡、
/// 会话选中态等核心界面元素跟随系统动态色。
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.chatBackground,
    required this.outgoingBubble,
    required this.onOutgoingBubble,
    required this.incomingBubble,
    required this.onIncomingBubble,
    required this.dateChip,
    required this.onDateChip,
    required this.threadSelected,
    required this.chatPattern,
    required this.bubbleShadow,
    required this.messageHighlight,
    required this.onMessageHighlight,
    required this.unreadSeparator,
    required this.onUnreadSeparator,
    required this.inputSurface,
    required this.sheetSurface,
    required this.skeletonBase,
    required this.skeletonHighlight,
  });

  /// 聊天区背景（WhatsApp/Telegram 风的特征底色）。
  final Color chatBackground;

  /// 自己发出的气泡。
  final Color outgoingBubble;
  final Color onOutgoingBubble;

  /// 对方 / 群成员发出的气泡。
  final Color incomingBubble;
  final Color onIncomingBubble;

  /// 居中的日期分隔 chip。
  final Color dateChip;
  final Color onDateChip;

  /// 会话列表中被选中项的背景。
  final Color threadSelected;

  /// 聊天背景点阵纹理色。
  final Color chatPattern;

  /// 气泡投影颜色。
  final Color bubbleShadow;

  /// 消息高亮（搜索命中 / 引用跳转）背景与前景。
  final Color messageHighlight;
  final Color onMessageHighlight;

  /// 未读分隔条背景与前景。
  final Color unreadSeparator;
  final Color onUnreadSeparator;

  /// 输入框 / 搜索框填充表面。
  final Color inputSurface;

  /// 底部弹窗表面。
  final Color sheetSurface;

  /// 骨架屏占位的基色与高光（shimmer 在两者间扫动）。
  final Color skeletonBase;
  final Color skeletonHighlight;

  factory AppPalette.fromColorScheme(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    final chatBase = dark
        ? scheme.surfaceContainerLowest
        : scheme.surfaceContainerLow;
    final chatBackground = _blendOn(
      dark ? scheme.primaryContainer : scheme.secondaryContainer,
      chatBase,
      dark ? 0.16 : 0.24,
    );
    final outgoingBubble = _blendOn(
      scheme.primaryContainer,
      dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest,
      dark ? 0.62 : 0.74,
    );
    final incomingBubble = dark
        ? _blendOn(scheme.surfaceContainerHigh, chatBackground, 0.82)
        : _blendOn(scheme.surfaceContainerLowest, chatBackground, 0.9);
    final dateChip = _withOpacity(
      _blendOn(
        dark ? scheme.surfaceContainerHigh : scheme.surface,
        chatBackground,
        dark ? 0.78 : 0.9,
      ),
      dark ? 0.92 : 0.9,
    );
    final messageHighlight = _blendOn(
      scheme.tertiaryContainer,
      chatBackground,
      dark ? 0.5 : 0.62,
    );
    final unreadSeparator = _blendOn(
      scheme.primaryContainer,
      chatBackground,
      dark ? 0.86 : 0.92,
    );

    return AppPalette(
      chatBackground: chatBackground,
      outgoingBubble: outgoingBubble,
      onOutgoingBubble: _legible(
        scheme.onPrimaryContainer,
        outgoingBubble,
        scheme.onSurface,
      ),
      incomingBubble: incomingBubble,
      onIncomingBubble: _legible(
        scheme.onSurface,
        incomingBubble,
        scheme.onSurfaceVariant,
      ),
      dateChip: dateChip,
      onDateChip: _legible(scheme.onSurfaceVariant, dateChip, scheme.onSurface),
      threadSelected: _blendOn(
        scheme.primaryContainer,
        scheme.surfaceContainerLow,
        dark ? 0.34 : 0.48,
      ),
      chatPattern: _withOpacity(
        _legible(scheme.onSurfaceVariant, chatBackground, scheme.primary),
        dark ? 0.06 : 0.045,
      ),
      bubbleShadow: Colors.black.withValues(alpha: dark ? 0.24 : 0.07),
      messageHighlight: messageHighlight,
      onMessageHighlight: _legible(
        scheme.onTertiaryContainer,
        messageHighlight,
        scheme.onSurface,
      ),
      unreadSeparator: unreadSeparator,
      onUnreadSeparator: _legible(
        scheme.onPrimaryContainer,
        unreadSeparator,
        scheme.onSurface,
      ),
      inputSurface: scheme.surfaceContainerHigh,
      sheetSurface: scheme.surfaceContainerLow,
      skeletonBase: scheme.surfaceContainerHigh,
      skeletonHighlight: scheme.surfaceContainerHighest,
    );
  }

  @override
  AppPalette copyWith({
    Color? chatBackground,
    Color? outgoingBubble,
    Color? onOutgoingBubble,
    Color? incomingBubble,
    Color? onIncomingBubble,
    Color? dateChip,
    Color? onDateChip,
    Color? threadSelected,
    Color? chatPattern,
    Color? bubbleShadow,
    Color? messageHighlight,
    Color? onMessageHighlight,
    Color? unreadSeparator,
    Color? onUnreadSeparator,
    Color? inputSurface,
    Color? sheetSurface,
    Color? skeletonBase,
    Color? skeletonHighlight,
  }) {
    return AppPalette(
      chatBackground: chatBackground ?? this.chatBackground,
      outgoingBubble: outgoingBubble ?? this.outgoingBubble,
      onOutgoingBubble: onOutgoingBubble ?? this.onOutgoingBubble,
      incomingBubble: incomingBubble ?? this.incomingBubble,
      onIncomingBubble: onIncomingBubble ?? this.onIncomingBubble,
      dateChip: dateChip ?? this.dateChip,
      onDateChip: onDateChip ?? this.onDateChip,
      threadSelected: threadSelected ?? this.threadSelected,
      chatPattern: chatPattern ?? this.chatPattern,
      bubbleShadow: bubbleShadow ?? this.bubbleShadow,
      messageHighlight: messageHighlight ?? this.messageHighlight,
      onMessageHighlight: onMessageHighlight ?? this.onMessageHighlight,
      unreadSeparator: unreadSeparator ?? this.unreadSeparator,
      onUnreadSeparator: onUnreadSeparator ?? this.onUnreadSeparator,
      inputSurface: inputSurface ?? this.inputSurface,
      sheetSurface: sheetSurface ?? this.sheetSurface,
      skeletonBase: skeletonBase ?? this.skeletonBase,
      skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
    );
  }

  @override
  AppPalette lerp(covariant ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      chatBackground: Color.lerp(chatBackground, other.chatBackground, t)!,
      outgoingBubble: Color.lerp(outgoingBubble, other.outgoingBubble, t)!,
      onOutgoingBubble: Color.lerp(
        onOutgoingBubble,
        other.onOutgoingBubble,
        t,
      )!,
      incomingBubble: Color.lerp(incomingBubble, other.incomingBubble, t)!,
      onIncomingBubble: Color.lerp(
        onIncomingBubble,
        other.onIncomingBubble,
        t,
      )!,
      dateChip: Color.lerp(dateChip, other.dateChip, t)!,
      onDateChip: Color.lerp(onDateChip, other.onDateChip, t)!,
      threadSelected: Color.lerp(threadSelected, other.threadSelected, t)!,
      chatPattern: Color.lerp(chatPattern, other.chatPattern, t)!,
      bubbleShadow: Color.lerp(bubbleShadow, other.bubbleShadow, t)!,
      messageHighlight: Color.lerp(
        messageHighlight,
        other.messageHighlight,
        t,
      )!,
      onMessageHighlight: Color.lerp(
        onMessageHighlight,
        other.onMessageHighlight,
        t,
      )!,
      unreadSeparator: Color.lerp(unreadSeparator, other.unreadSeparator, t)!,
      onUnreadSeparator: Color.lerp(
        onUnreadSeparator,
        other.onUnreadSeparator,
        t,
      )!,
      inputSurface: Color.lerp(inputSurface, other.inputSurface, t)!,
      sheetSurface: Color.lerp(sheetSurface, other.sheetSurface, t)!,
      skeletonBase: Color.lerp(skeletonBase, other.skeletonBase, t)!,
      skeletonHighlight: Color.lerp(
        skeletonHighlight,
        other.skeletonHighlight,
        t,
      )!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  /// 当前主题下的 IM 语义色。
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ??
      AppPalette.fromColorScheme(Theme.of(this).colorScheme);
}

Color _blendOn(Color foreground, Color background, double alpha) {
  return Color.alphaBlend(_withOpacity(foreground, alpha), background);
}

Color _withOpacity(Color color, double alpha) {
  return color.withValues(alpha: alpha.clamp(0, 1).toDouble());
}

Color _legible(Color preferred, Color background, Color fallback) {
  if (_contrastRatio(preferred, background) >= 4.5) return preferred;
  if (_contrastRatio(fallback, background) >= 4.5) return fallback;
  return _contrastRatio(Colors.black, background) >
          _contrastRatio(Colors.white, background)
      ? Colors.black
      : Colors.white;
}

double _contrastRatio(Color a, Color b) {
  final aLuminance = a.computeLuminance();
  final bLuminance = b.computeLuminance();
  final lighter = aLuminance > bLuminance ? aLuminance : bLuminance;
  final darker = aLuminance > bLuminance ? bLuminance : aLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
