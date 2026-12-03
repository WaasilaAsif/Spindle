import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/domain/player/sound.dart';

void main() {
  test('modes map to surround + room and back', () {
    const s = SoundState();
    expect(s.mode, SpatialMode.off);
    expect(s.withMode(SpatialMode.threeD).mode, SpatialMode.threeD);
    expect(s.withMode(SpatialMode.fourD).room, isNot(Room.off));
    expect(s.withMode(SpatialMode.fourD).mode, SpatialMode.fourD);
    expect(s.withMode(SpatialMode.fourD).withMode(SpatialMode.off).surround, 0);
  });

  test('values are clamped; JSON round trip; tolerant parsing', () {
    final s = const SoundState().copyWith(crossfadeSec: 99, surround: -5);
    expect(s.crossfadeSec, SoundState.maxCrossfade);
    expect(s.surround, 0);
    const t = SoundState(crossfadeSec: 6, surround: 800, room: Room.plate);
    final back = SoundState.fromJson(t.toJson());
    expect((back.crossfadeSec, back.surround, back.room), (6, 800, Room.plate));
    expect(SoundState.fromJson('{bad').crossfadeSec, 0);
  });

  test('crossfade never takes more than a third of a short song', () {
    expect(
      crossfadeFor(6, const Duration(minutes: 3)),
      const Duration(seconds: 6),
    );
    expect(
      crossfadeFor(6, const Duration(seconds: 9)),
      const Duration(seconds: 3),
    );
  });

  test('equal-power volumes start, cross and end correctly', () {
    expect(crossfadeVolumes(0), (0.0, 1.0));
    final (i, o) = crossfadeVolumes(0.5);
    expect(i, closeTo(o, 1e-9));
    expect(i * i + o * o, closeTo(1, 1e-9)); // constant power
    final (i1, o1) = crossfadeVolumes(1);
    expect(i1, closeTo(1, 1e-9));
    expect(o1, closeTo(0, 1e-9));
  });
}
