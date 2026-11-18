import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/ui/theme/app_dimens.dart';
import 'package:my_resp/ui/theme/app_palette.dart';

void main() {
  group('WindowSizeClass.of', () {
    test('classifies widths into Material 3 size classes', () {
      expect(WindowSizeClass.of(0), WindowSizeClass.compact);
      expect(WindowSizeClass.of(599.9), WindowSizeClass.compact);
      expect(WindowSizeClass.of(600), WindowSizeClass.medium);
      expect(WindowSizeClass.of(839.9), WindowSizeClass.medium);
      expect(WindowSizeClass.of(840), WindowSizeClass.expanded);
      expect(WindowSizeClass.of(1239.9), WindowSizeClass.expanded);
      expect(WindowSizeClass.of(1240), WindowSizeClass.large);
      expect(WindowSizeClass.of(2000), WindowSizeClass.large);
    });

    test('exposes layout-intent helpers', () {
      expect(WindowSizeClass.compact.isCompact, isTrue);
      expect(WindowSizeClass.compact.hasRail, isFalse);
      expect(WindowSizeClass.compact.isTwoPane, isFalse);

      expect(WindowSizeClass.medium.hasRail, isTrue);
      expect(WindowSizeClass.medium.isTwoPane, isFalse);

      expect(WindowSizeClass.expanded.hasRail, isTrue);
      expect(WindowSizeClass.expanded.isTwoPane, isTrue);

      expect(WindowSizeClass.large.isTwoPane, isTrue);
    });
  });

  group('AppLayout.sidePanelWidth', () {
    test('scales with width but clamps to a sensible range', () {
      expect(AppLayout.sidePanelWidth(900), 320); // 288 -> clamp up
      expect(AppLayout.sidePanelWidth(1200), 384); // 384 within range
      expect(AppLayout.sidePanelWidth(3000), 420); // 960 -> clamp down
    });
  });

  group('AppPalette new semantic tokens', () {
    test('fromColorScheme wires every new token', () {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF0B7A75));
      final palette = AppPalette.fromColorScheme(scheme);

      expect(palette.inputSurface, scheme.surfaceContainerHigh);
      expect(palette.sheetSurface, scheme.surfaceContainerLow);
      expect(palette.skeletonBase, isNot(equals(palette.skeletonHighlight)));
      // 高亮 / 未读分隔均有可读前景。
      expect(palette.onMessageHighlight, isNotNull);
      expect(palette.onUnreadSeparator, isNotNull);
    });

    test('copyWith overrides only the targeted field', () {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF0B7A75));
      final palette = AppPalette.fromColorScheme(scheme);
      const sentinel = Color(0xFF123456);

      final updated = palette.copyWith(messageHighlight: sentinel);
      expect(updated.messageHighlight, sentinel);
      expect(updated.unreadSeparator, palette.unreadSeparator);
      expect(updated.inputSurface, palette.inputSurface);
    });

    test('lerp returns endpoints for the new tokens', () {
      final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF0B7A75));
      final palette = AppPalette.fromColorScheme(scheme);

      expect(palette.lerp(palette, 0).messageHighlight, palette.messageHighlight);
      expect(palette.lerp(palette, 1).skeletonBase, palette.skeletonBase);
    });
  });
}
