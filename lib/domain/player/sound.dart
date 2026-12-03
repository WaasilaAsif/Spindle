// Crossfade and spatial (3D / 4D) settings. Pure Dart, unit-tested.

import 'dart:convert';
import 'dart:math' as math;

/// Room ambience, mapped to Android's PresetReverb presets (same numbers).
enum Room {
  off(0, 'Off'),
  smallRoom(1, 'Small room'),
  mediumRoom(2, 'Room'),
  largeRoom(3, 'Large room'),
  hall(4, 'Hall'),
  largeHall(5, 'Large hall'),
  plate(6, 'Plate');

  const Room(this.id, this.label);
  final int id;
  final String label;
}

/// The three quick choices on the Sound screen.
enum SpatialMode {
  off('Off'),
  threeD('3D'),
  fourD('4D');

  const SpatialMode(this.label);
  final String label;
}

class SoundState {
  const SoundState({
    this.crossfadeSec = 0,
    this.surround = 0,
    this.room = Room.off,
  });

  /// 0 = off (true gapless), otherwise 1–12 seconds of overlap.
  final int crossfadeSec;

  /// 3D surround strength, 0–1000 (Android Virtualizer units).
  final int surround;

  /// Room ambience; with surround this is what "4D" means here.
  final Room room;

  static const maxCrossfade = 12;

  /// 3D: wide surround. 4D: full surround plus a hall around you.
  static const threeD = (surround: 750, room: Room.off);
  static const fourD = (surround: 1000, room: Room.hall);

  SpatialMode get mode => surround == 0 && room == Room.off
      ? SpatialMode.off
      : room == Room.off
      ? SpatialMode.threeD
      : SpatialMode.fourD;

  SoundState withMode(SpatialMode m) => switch (m) {
    SpatialMode.off => copyWith(surround: 0, room: Room.off),
    SpatialMode.threeD => copyWith(
      surround: threeD.surround,
      room: threeD.room,
    ),
    SpatialMode.fourD => copyWith(surround: fourD.surround, room: fourD.room),
  };

  SoundState copyWith({int? crossfadeSec, int? surround, Room? room}) =>
      SoundState(
        crossfadeSec: (crossfadeSec ?? this.crossfadeSec).clamp(
          0,
          maxCrossfade,
        ),
        surround: (surround ?? this.surround).clamp(0, 1000),
        room: room ?? this.room,
      );

  String toJson() =>
      jsonEncode({'xf': crossfadeSec, 'sur': surround, 'room': room.name});

  /// Tolerant: anything malformed gives the defaults (all off).
  static SoundState fromJson(String? s) {
    if (s == null || s.isEmpty) return const SoundState();
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return const SoundState().copyWith(
        crossfadeSec: m['xf'] as int? ?? 0,
        surround: m['sur'] as int? ?? 0,
        room: Room.values.asNameMap()[m['room']] ?? Room.off,
      );
    } catch (_) {
      return const SoundState();
    }
  }
}

/// How long to overlap two songs: the setting, but never more than a third
/// of the outgoing song (short clips would otherwise be mostly fade).
Duration crossfadeFor(int settingSec, Duration trackLength) {
  final want = Duration(seconds: settingSec);
  final cap = trackLength ~/ 3;
  return want < cap ? want : cap;
}

/// Equal-power fade: (incoming, outgoing) volume at progress [k] 0–1, so
/// the overall loudness doesn't dip in the middle of a crossfade.
(double, double) crossfadeVolumes(double k) {
  final t = k.clamp(0.0, 1.0) * math.pi / 2;
  return (math.sin(t), math.cos(t));
}
