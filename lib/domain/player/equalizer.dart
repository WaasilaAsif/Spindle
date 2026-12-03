// Equalizer presets and saved state. Pure Dart, unit-tested.
//
// Phones expose different band counts and frequencies (usually 5 bands at
// about 60 Hz, 230 Hz, 910 Hz, 3.6 kHz, 14 kHz), so presets are curves over
// frequency and get sampled at whatever bands the device has.

import 'dart:convert';
import 'dart:math' as math;

enum EqPreset {
  flat('Flat'),
  bassBoost('Bass boost'),
  trebleBoost('Treble boost'),
  vocal('Vocal'),
  loudness('Loudness'),
  warm('Warm'),
  custom('Custom');

  const EqPreset(this.label);
  final String label;

  /// Gain in dB at [hz] (before clamping to the device's range).
  double gainAt(double hz) {
    // Position on a log scale: 0 at 60 Hz, 1 at 14 kHz.
    final x = ((math.log(hz) - math.log(60)) / (math.log(14000) - math.log(60)))
        .clamp(0.0, 1.0);
    return switch (this) {
      flat || custom => 0,
      bassBoost => 6 * math.pow(1 - x, 2).toDouble(),
      trebleBoost => 6 * math.pow(x, 2).toDouble(),
      // Lift the 1–4 kHz presence region, ease off the lows.
      vocal =>
        4 * math.exp(-math.pow((x - 0.68) / 0.18, 2)) -
            2 * (1 - x) * (x < 0.3 ? 1 : 0),
      // "Smile": lows and highs up, mids flat.
      loudness => 5 * math.pow(2 * x - 1, 2).toDouble(),
      warm => 3 * (1 - x) - 2 * math.pow(x, 3).toDouble(),
    };
  }

  /// Gains for bands at [centersHz], rounded to 0.5 dB and clamped.
  List<double> gainsFor(List<double> centersHz, double minDb, double maxDb) => [
    for (final f in centersHz)
      ((gainAt(f) * 2).round() / 2).clamp(minDb, maxDb).toDouble(),
  ];
}

/// What the user chose; saved in key_values as JSON.
class EqState {
  const EqState({
    this.enabled = false,
    this.preset = EqPreset.flat,
    this.customGains = const [],
  });

  final bool enabled;
  final EqPreset preset;

  /// Per-band dB for [EqPreset.custom], in the device's band order.
  final List<double> customGains;

  /// Gains to apply for the device's bands.
  List<double> gains(List<double> centersHz, double minDb, double maxDb) {
    if (preset == EqPreset.custom && customGains.length == centersHz.length) {
      return [for (final g in customGains) g.clamp(minDb, maxDb).toDouble()];
    }
    return preset.gainsFor(centersHz, minDb, maxDb);
  }

  EqState copyWith({
    bool? enabled,
    EqPreset? preset,
    List<double>? customGains,
  }) => EqState(
    enabled: enabled ?? this.enabled,
    preset: preset ?? this.preset,
    customGains: customGains ?? this.customGains,
  );

  String toJson() =>
      jsonEncode({'on': enabled, 'preset': preset.name, 'custom': customGains});

  /// Tolerant: anything malformed gives the default (off, flat).
  static EqState fromJson(String? s) {
    if (s == null || s.isEmpty) return const EqState();
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return EqState(
        enabled: m['on'] as bool? ?? false,
        preset: EqPreset.values.asNameMap()[m['preset']] ?? EqPreset.flat,
        customGains: [
          for (final g in (m['custom'] as List? ?? const []))
            (g as num).toDouble(),
        ],
      );
    } catch (_) {
      return const EqState();
    }
  }
}
