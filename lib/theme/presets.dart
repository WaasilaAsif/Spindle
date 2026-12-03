import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Built-in presets. Original palettes — no third-party brand colours.
abstract final class Presets {
  static const _fast = Duration(milliseconds: 140);
  static const _medium = Duration(milliseconds: 260);
  static const _slow = Duration(milliseconds: 420);
  static const _curve = Cubic(0.2, 0.0, 0.0, 1.0); // emphasized decelerate

  /// Warm paper and ink, one vermilion accent. Quiet, typographic.
  static const minimalLight = SpindleTokens(
    id: 'minimal-light',
    name: 'Minimal · Light',
    brightness: Brightness.light,
    background: Color(0xFFF4F1EA),
    surface: Color(0xFFECE8DF),
    surfaceRaised: Color(0xFFFFFDF8),
    ink: Color(0xFF1A1917),
    inkMuted: Color(0xFF5E5A53),
    inkFaint: Color(0xFF9A958B),
    accent: Color(0xFFD9481C),
    onAccent: Color(0xFFFFFBF5),
    divider: Color(0x1F1A1917),
    radiusSm: 6,
    radiusMd: 12,
    radiusLg: 22,
    artRadius: 6,
    rowHeight: 64,
    motionFast: _fast,
    motionMedium: _medium,
    motionSlow: _slow,
    curve: _curve,
    playerLayout: PlayerLayout.minimal,
    useArtAccent: true,
  );

  /// Same voice at night: graphite and bone, warm amber accent.
  static const minimalDark = SpindleTokens(
    id: 'minimal-dark',
    name: 'Minimal · Dark',
    brightness: Brightness.dark,
    background: Color(0xFF131211),
    surface: Color(0xFF1C1A18),
    surfaceRaised: Color(0xFF25221F),
    ink: Color(0xFFEDE8DF),
    inkMuted: Color(0xFFA39D92),
    inkFaint: Color(0xFF6A655D),
    accent: Color(0xFFFF7A3D),
    onAccent: Color(0xFF1A0E06),
    divider: Color(0x1FEDE8DF),
    radiusSm: 6,
    radiusMd: 12,
    radiusLg: 22,
    artRadius: 6,
    rowHeight: 64,
    motionFast: _fast,
    motionMedium: _medium,
    motionSlow: _slow,
    curve: _curve,
    playerLayout: PlayerLayout.minimal,
    useArtAccent: true,
  );

  /// Dense, art-forward, near-black with a bright emerald accent.
  static const streamingDark = SpindleTokens(
    id: 'streaming-dark',
    name: 'Night Stream',
    brightness: Brightness.dark,
    background: Color(0xFF0A0A0C),
    surface: Color(0xFF151519),
    surfaceRaised: Color(0xFF202027),
    ink: Color(0xFFF5F5F7),
    inkMuted: Color(0xFFA6A6B0),
    inkFaint: Color(0xFF64646E),
    accent: Color(0xFF50C878), // emerald, owner's pick
    onAccent: Color(0xFF04170C),
    divider: Color(0x14FFFFFF),
    radiusSm: 8,
    radiusMd: 14,
    radiusLg: 28,
    artRadius: 10,
    rowHeight: 60,
    motionFast: _fast,
    motionMedium: _medium,
    motionSlow: _slow,
    curve: _curve,
    playerLayout: PlayerLayout.streaming,
    useArtAccent: true,
  );

  static const all = [minimalLight, minimalDark, streamingDark];

  /// Pseudo-preset: Minimal, light or dark following the system setting.
  static const followSystemId = 'minimal-system';

  static SpindleTokens byId(String? id) =>
      all.firstWhere((p) => p.id == id, orElse: () => minimalLight);
}
