import 'package:flutter/material.dart';

/// Centralizes the app's Material You color tuning.
///
/// Android dynamic color is a good input, but it can be too gray, too pale, or
/// too close between surface roles for a dense chat UI. This tuner keeps the
/// dynamic hue while rebuilding a practical Material 3 scheme with predictable
/// contrast and subtly tinted surfaces.
abstract final class AppColorTuner {
  static ColorScheme resolveScheme({
    required Brightness brightness,
    required Color fallbackSeed,
    ColorScheme? dynamicScheme,
  }) {
    final source = dynamicScheme?.brightness == brightness
        ? dynamicScheme!
        : ColorScheme.fromSeed(seedColor: fallbackSeed, brightness: brightness);
    final seed = _usableSeedColor(
      source.primary,
      fallbackSeed: fallbackSeed,
      brightness: brightness,
    );
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    return _tintSurfaces(scheme);
  }

  static Color _usableSeedColor(
    Color source, {
    required Color fallbackSeed,
    required Brightness brightness,
  }) {
    final sourceHsl = HSLColor.fromColor(source);
    final fallbackHsl = HSLColor.fromColor(fallbackSeed);
    final sourceIsNeutral = sourceHsl.saturation < 0.08;
    final saturation = sourceIsNeutral
        ? fallbackHsl.saturation
        : sourceHsl.saturation;
    final lightness = sourceIsNeutral
        ? fallbackHsl.lightness
        : sourceHsl.lightness;

    final tunedSaturation = saturation.clamp(0.36, 0.72).toDouble();
    final tunedLightness = switch (brightness) {
      Brightness.light => lightness.clamp(0.36, 0.54).toDouble(),
      Brightness.dark => lightness.clamp(0.46, 0.66).toDouble(),
    };

    return HSLColor.fromAHSL(
      1,
      sourceIsNeutral ? fallbackHsl.hue : sourceHsl.hue,
      tunedSaturation,
      tunedLightness,
    ).toColor();
  }

  static ColorScheme _tintSurfaces(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return scheme.copyWith(
      surface: _blendOn(scheme.primary, scheme.surface, dark ? 0.035 : 0.012),
      surfaceContainerLowest: _blendOn(
        scheme.primary,
        scheme.surfaceContainerLowest,
        dark ? 0.018 : 0.004,
      ),
      surfaceContainerLow: _blendOn(
        scheme.primary,
        scheme.surfaceContainerLow,
        dark ? 0.026 : 0.008,
      ),
      surfaceContainer: _blendOn(
        scheme.primary,
        scheme.surfaceContainer,
        dark ? 0.034 : 0.012,
      ),
      surfaceContainerHigh: _blendOn(
        scheme.primary,
        scheme.surfaceContainerHigh,
        dark ? 0.042 : 0.016,
      ),
      surfaceContainerHighest: _blendOn(
        scheme.primary,
        scheme.surfaceContainerHighest,
        dark ? 0.052 : 0.022,
      ),
    );
  }

  static Color _blendOn(Color foreground, Color background, double alpha) {
    return Color.alphaBlend(
      foreground.withValues(alpha: alpha.clamp(0, 1).toDouble()),
      background,
    );
  }
}
