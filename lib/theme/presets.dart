import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Built-in presets. Original palettes — no third-party brand colours.
abstract final class Presets {
  static const _fast = Duration(milliseconds: 140);
  static const _medium = Duration(milliseconds: 260);
  static const _slow = Duration(milliseconds: 420);
  static const _font = 'Outfit'; // bundled, OFL (assets/fonts)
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
    fontFamily: _font,
    displayFontFamily: _font,
  );

  /// Minimal at night: blue-black ink with a warm rose accent (owner's pick,
  /// replaces graphite + amber). Also the dark half of "match system".
  static const minimalDark = SpindleTokens(
    id: 'minimal-dark', // id kept so saved settings still resolve
    name: 'Ink & Rose',
    brightness: Brightness.dark,
    background: Color(0xFF101116),
    surface: Color(0xFF16171E),
    surfaceRaised: Color(0xFF1C1E26),
    ink: Color(0xFFF2F2F5),
    inkMuted: Color(0xFF9A9CAB),
    inkFaint: Color(0xFF62646F),
    accent: Color(0xFFFF6B8B),
    onAccent: Color(0xFF2A0811),
    divider: Color(0x1FF2F2F5),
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
    fontFamily: _font,
    displayFontFamily: _font,
  );

  /// Alternative Minimal dark: deep blue-grey with a clear sky-blue accent.
  static const inkSky = SpindleTokens(
    id: 'ink-sky',
    name: 'Ink & Sky',
    brightness: Brightness.dark,
    background: Color(0xFF0D1117),
    surface: Color(0xFF131922),
    surfaceRaised: Color(0xFF19202B),
    ink: Color(0xFFEEF3F8),
    inkMuted: Color(0xFF93A1B3),
    inkFaint: Color(0xFF5B6878),
    accent: Color(0xFF5AB0FF),
    onAccent: Color(0xFF04172B),
    divider: Color(0x1FEEF3F8),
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
    fontFamily: _font,
    displayFontFamily: _font,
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
    fontFamily: _font,
    displayFontFamily: _font,
  );

  static const all = [minimalLight, minimalDark, inkSky, streamingDark];

  /// Pseudo-preset: Minimal, light or dark following the system setting.
  static const followSystemId = 'minimal-system';

  static SpindleTokens byId(String? id) =>
      all.firstWhere((p) => p.id == id, orElse: () => minimalLight);
}
