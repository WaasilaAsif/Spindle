// Rewind: listening stats computed from play events. Pure Dart, unit-tested.

import '../library/playlist_logic.dart';
import '../library/track_info.dart';

/// One listening session of a track, joined with the track's current
/// (edited) metadata.
class ListenEvent {
  const ListenEvent({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.album,
    required this.genre,
    required this.uri,
    required this.albumSourceId,
    required this.durationMs,
    required this.startedAtMs,
    required this.listenedMs,
  });
  final String trackId;
  final String title;
  final String artist;
  final String album;
  final String genre;
  final String uri;
  final String albumSourceId;
  final int durationMs;
  final int startedAtMs;
  final int listenedMs;
}

class Ranked<T> {
  const Ranked(this.item, this.plays, this.listenedMs);
  final T item;
  final int plays;
  final int listenedMs;
}

enum Persona { nightOwl, earlyBird, daytime }

class RewindStats {
  const RewindStats({
    required this.totalListenedMs,
    required this.plays,
    required this.distinctSongs,
    required this.topSongs,
    required this.topArtists,
    required this.topGenres,
    required this.hourly,
    required this.longestStreakDays,
    required this.persona,
    required this.firstSong,
  });

  final int totalListenedMs;
  final int plays;
  final int distinctSongs;
  final List<Ranked<ListenEvent>> topSongs; // item = a sample event of the song
  final List<Ranked<String>> topArtists;
  final List<Ranked<String>> topGenres;

  /// Listening ms per local hour of day, 24 entries.
  final List<int> hourly;
  final int longestStreakDays;
  final Persona persona;

  /// Earliest event in the period ("where it started").
  final ListenEvent? firstSong;

  bool get isEmpty => totalListenedMs == 0;
  int get minutes => totalListenedMs ~/ 60000;
}

/// [events] may be in any order. [top] limits each ranking.
RewindStats computeRewind(List<ListenEvent> events, {int top = 5}) {
  var total = 0;
  var plays = 0;
  final songs = <String, (ListenEvent, int, int)>{};
  final artists = <String, (String, int, int)>{};
  final genres = <String, (String, int, int)>{};
  final hourly = List.filled(24, 0);
  final days = <int>{};
  ListenEvent? first;

  void bump(
    Map<String, (String, int, int)> m,
    String name,
    bool counted,
    int ms,
  ) {
    final key = name.toLowerCase();
    final (shown, p, l) = m[key] ?? (name, 0, 0);
    m[key] = (shown, p + (counted ? 1 : 0), l + ms);
  }

  for (final e in events) {
    total += e.listenedMs;
    final counted = countsAsPlay(
      Duration(milliseconds: e.listenedMs),
      Duration(milliseconds: e.durationMs),
    );
    if (counted) plays++;

    final (sample, p, l) = songs[e.trackId] ?? (e, 0, 0);
    songs[e.trackId] = (sample, p + (counted ? 1 : 0), l + e.listenedMs);
    if (e.artist.trim().isNotEmpty) {
      bump(artists, e.artist.trim(), counted, e.listenedMs);
    }
    for (final g in splitGenres(e.genre)) {
      bump(genres, g, counted, e.listenedMs);
    }

    final t = DateTime.fromMillisecondsSinceEpoch(e.startedAtMs);
    hourly[t.hour] += e.listenedMs;
    days.add(
      DateTime(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000,
    );
    if (first == null || e.startedAtMs < first.startedAtMs) first = e;
  }

  // Rank by plays, then by listening time (so long tracks still surface).
  int byPlays<T>(Ranked<T> a, Ranked<T> b) => b.plays != a.plays
      ? b.plays.compareTo(a.plays)
      : b.listenedMs.compareTo(a.listenedMs);

  List<Ranked<String>> rank(Map<String, (String, int, int)> m) => ([
    for (final v in m.values) Ranked(v.$1, v.$2, v.$3),
  ]..sort(byPlays)).take(top).toList();

  return RewindStats(
    totalListenedMs: total,
    plays: plays,
    distinctSongs: songs.length,
    topSongs: ([
      for (final v in songs.values) Ranked(v.$1, v.$2, v.$3),
    ]..sort(byPlays)).take(top).toList(),
    topArtists: rank(artists),
    topGenres: rank(genres),
    hourly: hourly,
    longestStreakDays: longestStreak(days),
    persona: personaFor(hourly),
    firstSong: first,
  );
}

/// Longest run of consecutive day numbers.
int longestStreak(Set<int> dayNumbers) {
  if (dayNumbers.isEmpty) return 0;
  final d = dayNumbers.toList()..sort();
  var best = 1, run = 1;
  for (var i = 1; i < d.length; i++) {
    run = d[i] == d[i - 1] + 1 ? run + 1 : 1;
    if (run > best) best = run;
  }
  return best;
}

/// Night owl: most listening 22:00–04:59; early bird: 05:00–09:59.
Persona personaFor(List<int> hourly) {
  int sum(Iterable<int> hours) => hours.fold(0, (a, h) => a + hourly[h]);
  final night = sum([22, 23, 0, 1, 2, 3, 4]);
  final morning = sum([5, 6, 7, 8, 9]);
  final day = sum(List.generate(12, (i) => i + 10));
  if (night >= morning && night >= day && night > 0) return Persona.nightOwl;
  if (morning >= day && morning > 0) return Persona.earlyBird;
  return Persona.daytime;
}
