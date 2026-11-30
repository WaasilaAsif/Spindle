import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/domain/stats/rewind.dart';

ListenEvent ev(
  String id, {
  String artist = 'A',
  String genre = '',
  int listenedS = 200,
  int durationS = 200,
  DateTime? at,
}) => ListenEvent(
  trackId: id,
  title: 'T$id',
  artist: artist,
  album: '',
  genre: genre,
  uri: '',
  albumSourceId: '',
  durationMs: durationS * 1000,
  startedAtMs: (at ?? DateTime(2026, 11, 1, 14)).millisecondsSinceEpoch,
  listenedMs: listenedS * 1000,
);

void main() {
  test('empty', () {
    final s = computeRewind([]);
    expect(s.isEmpty, isTrue);
    expect(s.longestStreakDays, 0);
    expect(s.firstSong, isNull);
  });

  test('totals, plays and skips', () {
    final s = computeRewind([
      ev('1'),
      ev('1'),
      ev('2', listenedS: 5), // a skip: listened, but not a play
    ]);
    expect(s.totalListenedMs, 405000);
    expect(s.plays, 2);
    expect(s.distinctSongs, 2);
    expect(s.topSongs.first.item.trackId, '1');
    expect(s.topSongs.first.plays, 2);
  });

  test('artists merge case-insensitively; genres split', () {
    final s = computeRewind([
      ev('1', artist: 'Alan Walker', genre: 'EDM, Gym'),
      ev('2', artist: 'alan walker', genre: 'edm'),
      ev('3', artist: 'Sia', genre: 'Pop'),
    ]);
    expect(s.topArtists.first.item, 'Alan Walker');
    expect(s.topArtists.first.plays, 2);
    expect(s.topGenres.first.item, 'EDM');
    expect(s.topGenres.map((g) => g.item), containsAll(['Gym', 'Pop']));
  });

  test('streak counts consecutive days only', () {
    expect(longestStreak({1, 2, 3, 5, 6}), 3);
    expect(longestStreak({7}), 1);
  });

  test('persona from listening hours', () {
    final night = computeRewind([ev('1', at: DateTime(2026, 1, 1, 23))]);
    expect(night.persona, Persona.nightOwl);
    final early = computeRewind([ev('1', at: DateTime(2026, 1, 1, 7))]);
    expect(early.persona, Persona.earlyBird);
    final day = computeRewind([ev('1', at: DateTime(2026, 1, 1, 15))]);
    expect(day.persona, Persona.daytime);
  });

  test('first song of the period', () {
    final s = computeRewind([
      ev('late', at: DateTime(2026, 3, 1)),
      ev('early', at: DateTime(2026, 1, 1)),
    ]);
    expect(s.firstSong!.trackId, 'early');
  });
}
