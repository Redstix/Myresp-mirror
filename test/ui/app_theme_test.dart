import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/ui/theme/app_palette.dart';
import 'package:my_resp/ui/theme/app_theme.dart';

void main() {
  test('light theme tunes dynamic color into a practical chat palette', () {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFB3261E),
      brightness: Brightness.light,
    );

    final theme = AppTheme.light(scheme);
    final palette = theme.extension<AppPalette>()!;

    expect(theme.colorScheme.brightness, Brightness.light);
    expect(
      _hueDistance(theme.colorScheme.primary, scheme.primary),
      lessThan(8),
    );
    expect(theme.scaffoldBackgroundColor, theme.colorScheme.surface);
    expect(palette.chatBackground, isNot(equals(theme.colorScheme.surface)));
    expect(palette.outgoingBubble, isNot(equals(palette.incomingBubble)));
    expect(palette.dateChip, isNot(equals(palette.chatBackground)));
    expect(palette.threadSelected, isNot(equals(theme.colorScheme.surface)));
    expect(
      _contrast(palette.onOutgoingBubble, palette.outgoingBubble),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(palette.onIncomingBubble, palette.incomingBubble),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(palette.onDateChip, palette.dateChip),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('dark theme keeps readable chat surfaces', () {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6750A4),
      brightness: Brightness.dark,
    );

    final theme = AppTheme.dark(scheme);
    final palette = theme.extension<AppPalette>()!;

    expect(theme.colorScheme.brightness, Brightness.dark);
    expect(
      _hueDistance(theme.colorScheme.primary, scheme.primary),
      lessThan(8),
    );
    expect(palette.chatBackground, isNot(equals(theme.colorScheme.surface)));
    expect(palette.outgoingBubble, isNot(equals(palette.incomingBubble)));
    expect(palette.dateChip, isNot(equals(palette.chatBackground)));
    expect(palette.threadSelected, isNot(equals(theme.colorScheme.surface)));
    expect(
      _contrast(palette.onOutgoingBubble, palette.outgoingBubble),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(palette.onIncomingBubble, palette.incomingBubble),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(palette.onDateChip, palette.dateChip),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('neutral dynamic color falls back to the app seed hue', () {
    final neutral = ColorScheme.fromSeed(
      seedColor: Colors.grey,
      brightness: Brightness.light,
    );

    final theme = AppTheme.light(neutral);
    final tunedHue = HSLColor.fromColor(theme.colorScheme.primary).hue;
    final fallbackHue = HSLColor.fromColor(AppTheme.fallbackSeed).hue;

    expect((tunedHue - fallbackHue).abs(), lessThan(18));
  });
}

double _contrast(Color a, Color b) {
  final aLuminance = a.computeLuminance();
  final bLuminance = b.computeLuminance();
  final lighter = aLuminance > bLuminance ? aLuminance : bLuminance;
  final darker = aLuminance > bLuminance ? bLuminance : aLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

double _hueDistance(Color a, Color b) {
  final distance = (HSLColor.fromColor(a).hue - HSLColor.fromColor(b).hue)
      .abs();
  return distance > 180 ? 360 - distance : distance;
}
