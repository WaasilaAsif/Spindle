import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/domain/player/equalizer.dart';

void main() {
  const bands = [60.0, 230.0, 910.0, 3600.0, 14000.0];

  test('flat is all zero; bass boost lifts lows more than highs', () {
    expect(EqPreset.flat.gainsFor(bands, -15, 15), [0, 0, 0, 0, 0]);
    final bass = EqPreset.bassBoost.gainsFor(bands, -15, 15);
    expect(bass.first, greaterThan(bass.last));
    expect(bass.first, 6);
    final treble = EqPreset.trebleBoost.gainsFor(bands, -15, 15);
    expect(treble.last, greaterThan(treble.first));
  });

  test('gains are clamped to the device range and rounded to 0.5 dB', () {
    final g = EqPreset.bassBoost.gainsFor(bands, -3, 3);
    expect(g.every((v) => v >= -3 && v <= 3), isTrue);
    expect(g.every((v) => (v * 2) == (v * 2).roundToDouble()), isTrue);
  });

  test('custom gains are used only when they fit the band count', () {
    const s = EqState(preset: EqPreset.custom, customGains: [1, 2, 3, 4, 5]);
    expect(s.gains(bands, -15, 15), [1, 2, 3, 4, 5]);
    expect(s.gains(const [100, 1000, 10000], -15, 15), [0, 0, 0]);
  });

  test('JSON round trip and tolerant parsing', () {
    const s = EqState(
      enabled: true,
      preset: EqPreset.custom,
      customGains: [1.5, -2, 0, 3, 4],
    );
    final back = EqState.fromJson(s.toJson());
    expect(back.enabled, isTrue);
    expect(back.preset, EqPreset.custom);
    expect(back.customGains, [1.5, -2, 0, 3, 4]);
    expect(EqState.fromJson('nonsense').preset, EqPreset.flat);
    expect(EqState.fromJson(null).enabled, isFalse);
  });
}
