import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// How the Now Playing screen is laid out. Each value maps to a different
/// player widget tree; adding the iPod-style wheel later is just a new value
/// + widget, no refactor of the rest of the app.
enum PlayerLayout { minimal, streaming, wheel }

/// Design tokens for one theme preset. Widgets read these via
/// `context.tokens` instead of hard-coding colours, radii or durations, so a
/// future theme editor only has to produce a new [SpindleTokens].
///
/// Dart note: `ThemeExtension<T>` is Flutter's hook for attaching custom data
/// to `ThemeData`; `copyWith`/`lerp` let theme changes animate smoothly.
@immutable
class SpindleTokens extends ThemeExtension<SpindleTokens> {
  const SpindleTokens({
    required this.id,
    required this.name,
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.accent,
    required this.onAccent,
    required this.divider,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    required this.artRadius,
    required this.rowHeight,
    required this.motionFast,
    required this.motionMedium,
    required this.motionSlow,
    required this.curve,
    required this.playerLayout,
    required this.useArtAccent,
    this.fontFamily,
    this.displayFontFamily,
  });

  final String id;
  final String name;
  final Brightness brightness;

  // Colour
  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;
  final Color accent;
  final Color onAccent;
  final Color divider;

  // Shape
  final double radiusSm;
  final double radiusMd;
  final double radiusLg;
  final double artRadius;

  // Layout
  final double rowHeight;
  final PlayerLayout playerLayout;

  /// Whether the player tints itself with a colour taken from the album art.
  final bool useArtAccent;

  // Motion
  final Duration motionFast;
  final Duration motionMedium;
  final Duration motionSlow;
  final Curve curve;

  // Type: bundled font families (null = platform default)
  final String? fontFamily;
  final String? displayFontFamily;

  /// Same tokens with every duration zero — for the system "remove
  /// animations" setting, so widgets reading motion* need no checks.
  SpindleTokens withoutMotion() => SpindleTokens(
    id: id,
    name: name,
    brightness: brightness,
    background: background,
    surface: surface,
    surfaceRaised: surfaceRaised,
    ink: ink,
    inkMuted: inkMuted,
    inkFaint: inkFaint,
    accent: accent,
    onAccent: onAccent,
    divider: divider,
    radiusSm: radiusSm,
    radiusMd: radiusMd,
    radiusLg: radiusLg,
    artRadius: artRadius,
    rowHeight: rowHeight,
    motionFast: Duration.zero,
    motionMedium: Duration.zero,
    motionSlow: Duration.zero,
    curve: curve,
    playerLayout: playerLayout,
    useArtAccent: useArtAccent,
    fontFamily: fontFamily,
    displayFontFamily: displayFontFamily,
  );

  @override
  SpindleTokens copyWith({
    Color? accent,
    Color? onAccent,
    PlayerLayout? playerLayout,
    bool? useArtAccent,
  }) {
    return SpindleTokens(
      id: id,
      name: name,
      brightness: brightness,
      background: background,
      surface: surface,
      surfaceRaised: surfaceRaised,
      ink: ink,
      inkMuted: inkMuted,
      inkFaint: inkFaint,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      divider: divider,
      radiusSm: radiusSm,
      radiusMd: radiusMd,
      radiusLg: radiusLg,
      artRadius: artRadius,
      rowHeight: rowHeight,
      motionFast: motionFast,
      motionMedium: motionMedium,
      motionSlow: motionSlow,
      curve: curve,
      playerLayout: playerLayout ?? this.playerLayout,
      useArtAccent: useArtAccent ?? this.useArtAccent,
      fontFamily: fontFamily,
      displayFontFamily: displayFontFamily,
    );
  }

  @override
  SpindleTokens lerp(SpindleTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    double d(double a, double b) => lerpDouble(a, b, t)!;
    final pick = t < 0.5 ? this : other;
    return SpindleTokens(
      id: pick.id,
      name: pick.name,
      brightness: pick.brightness,
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceRaised: c(surfaceRaised, other.surfaceRaised),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      inkFaint: c(inkFaint, other.inkFaint),
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      divider: c(divider, other.divider),
      radiusSm: d(radiusSm, other.radiusSm),
      radiusMd: d(radiusMd, other.radiusMd),
      radiusLg: d(radiusLg, other.radiusLg),
      artRadius: d(artRadius, other.artRadius),
      rowHeight: d(rowHeight, other.rowHeight),
      motionFast: pick.motionFast,
      motionMedium: pick.motionMedium,
      motionSlow: pick.motionSlow,
      curve: pick.curve,
      playerLayout: pick.playerLayout,
      useArtAccent: pick.useArtAccent,
      fontFamily: pick.fontFamily,
      displayFontFamily: pick.displayFontFamily,
    );
  }
}

extension TokensX on BuildContext {
  /// `context.tokens.accent` etc. Throws early if a theme forgot its tokens.
  SpindleTokens get tokens => Theme.of(this).extension<SpindleTokens>()!;
}
