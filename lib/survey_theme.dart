import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Colors for surveys. Every role is optional; what you leave out keeps its
/// default.
@immutable
class WhiskrKitColors {
  /// Creates a set of survey colors.
  const WhiskrKitColors({
    this.accent,
    this.onAccent,
    this.background,
    this.text,
    this.secondaryText,
    this.selection,
  });

  /// Background of the primary button.
  final Color? accent;

  /// Text on the primary button. Left out with a custom [accent], it is black
  /// or white, whichever is easier to read on it.
  final Color? onAccent;

  /// Background of sheets, full-screen surveys and toasts.
  final Color? background;

  /// Titles, body text and the secondary button.
  final Color? text;

  /// Subtitles and descriptions.
  final Color? secondaryText;

  /// Selected multiple-choice options. Left out, it follows [accent].
  final Color? selection;

  @override
  bool operator ==(Object other) =>
      other is WhiskrKitColors &&
      other.accent == accent &&
      other.onAccent == onAccent &&
      other.background == background &&
      other.text == text &&
      other.secondaryText == secondaryText &&
      other.selection == selection;

  @override
  int get hashCode =>
      Object.hash(accent, onAccent, background, text, secondaryText, selection);
}

/// The look of surveys. See `FlutterWhiskrkit.setTheme`.
@immutable
class WhiskrKitTheme {
  /// Creates a theme. What you leave out keeps its default.
  const WhiskrKitTheme({
    this.colors = const WhiskrKitColors(),
    this.darkColors = const WhiskrKitColors(),
    this.buttonCornerRadius,
    this.toastCornerRadius,
    this.fontFamily,
  });

  /// Colors for light mode, and for dark mode where [darkColors] has none.
  final WhiskrKitColors colors;

  /// Colors that differ in dark mode.
  final WhiskrKitColors darkColors;

  /// Corner radius of the primary and secondary buttons, in logical pixels.
  final double? buttonCornerRadius;

  /// Corner radius of toasts, in logical pixels.
  final double? toastCornerRadius;

  /// Font of the survey text: a family from the `fonts` section of your app's
  /// `pubspec.yaml`. For a font that comes from a package, write
  /// `packages/<package>/<family>`.
  final String? fontFamily;

  @override
  bool operator ==(Object other) =>
      other is WhiskrKitTheme &&
      other.colors == colors &&
      other.darkColors == darkColors &&
      other.buttonCornerRadius == buttonCornerRadius &&
      other.toastCornerRadius == toastCornerRadius &&
      other.fontFamily == fontFamily;

  @override
  int get hashCode => Object.hash(
    colors,
    darkColors,
    buttonCornerRadius,
    toastCornerRadius,
    fontFamily,
  );
}

/// The map the native plugins read: `light` and `dark` colors as 0xAARRGGBB
/// numbers, the corner radii, and the font files from [surveyFonts]. The colors
/// that follow from others are worked out here, so the native side only fills in defaults. A color that is
/// absent is the default.
Map<String, Object> surveyThemeToMap(
  WhiskrKitTheme theme, {
  List<Map<String, Object>>? fonts,
}) {
  final light = _roles(theme.colors);
  final dark = {...light, ..._roles(theme.darkColors)};
  return {
    'light': _withDerivedColors(light),
    'dark': _withDerivedColors(dark),
    'buttonCornerRadius': ?theme.buttonCornerRadius,
    'toastCornerRadius': ?theme.toastCornerRadius,
    'fonts': ?fonts,
  };
}

/// The upright font files of [family], as `asset` and `weight`, looked up in
/// [manifest]: the parsed `FontManifest.json` that Flutter builds from every
/// `pubspec.yaml`. Throws an [ArgumentError] when the app doesn't bundle it.
List<Map<String, Object>> surveyFonts(String family, Object? manifest) {
  final families = (manifest as List<Object?>? ?? const [])
      .cast<Map<Object?, Object?>>();
  for (final entry in families) {
    if (entry['family'] != family) continue;
    final files = (entry['fonts'] as List<Object?>? ?? const [])
        .cast<Map<Object?, Object?>>();
    final upright = files.where((file) => file['style'] != 'italic');
    return [
      for (final file in upright.isEmpty ? files : upright)
        {
          'asset': file['asset']! as String,
          'weight': (file['weight'] as num?)?.toInt() ?? 400,
        },
    ];
  }
  throw ArgumentError.value(
    family,
    'fontFamily',
    'Not a font this app bundles. Add it to the fonts section of pubspec.yaml',
  );
}

Map<String, int> _roles(WhiskrKitColors colors) => {
  'accent': ?colors.accent?.toARGB32(),
  'onAccent': ?colors.onAccent?.toARGB32(),
  'background': ?colors.background?.toARGB32(),
  'text': ?colors.text?.toARGB32(),
  'secondaryText': ?colors.secondaryText?.toARGB32(),
  'selection': ?colors.selection?.toARGB32(),
};

Map<String, int> _withDerivedColors(Map<String, int> colors) {
  final accent = colors['accent'];
  final background = colors['background'];
  return {
    if (accent != null) ...{
      'onAccent': _readableOn(accent),
      'selection': accent,
    },
    if (background != null) 'selectionBackground': _raised(background),
    ...colors,
  };
}

List<int> _channels(int color) => [
  (color >> 16) & 0xff,
  (color >> 8) & 0xff,
  color & 0xff,
];

/// Black or white, whichever has the higher WCAG contrast with [color].
int _readableOn(int color) {
  final [r, g, b] = _channels(color).map((channel) {
    final value = channel / 255;
    return value <= 0.04045
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  }).toList();
  final luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  final contrastWithBlack = (luminance + 0.05) / 0.05;
  final contrastWithWhite = 1.05 / (luminance + 0.05);
  return contrastWithBlack > contrastWithWhite ? 0xff000000 : 0xffffffff;
}

/// The background behind answer options on a custom background: that color
/// mixed 10% toward white if it is dark, or toward black if it is light, so
/// custom text stays readable on the options.
int _raised(int color) {
  final [r, g, b] = _channels(color);
  final target = 0.2126 * r + 0.7152 * g + 0.0722 * b < 128 ? 255 : 0;
  int mix(int channel) => (channel + (target - channel) * 0.1).round();
  final alpha = (color >> 24) & 0xff;
  return (alpha << 24) | (mix(r) << 16) | (mix(g) << 8) | mix(b);
}
