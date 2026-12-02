import 'package:drift/drift.dart';

import '../../domain/library/grouping.dart';
import '../../domain/library/track_info.dart';
import 'database.dart';

/// The user's metadata edits. Files are never touched: overrides live in
/// TrackEdits and are layered over the file's tags whenever a row is written.
extension Edits on AppDatabase {
  Future<Map<String, TrackEdit>> editsById() async => {
    for (final e in await select(trackEdits).get()) e.trackId: _toEdit(e),
  };

  Future<TrackEdit?> editFor(String trackId) async {
    final e = await (select(
      trackEdits,
    )..where((t) => t.trackId.equals(trackId))).getSingleOrNull();
    return e == null ? null : _toEdit(e);
  }

  /// Saves overrides for [trackIds]; non-null fields in [change] replace
  /// earlier ones. Visible rows update immediately (no rescan needed).
  Future<void> saveEdits(List<String> trackIds, TrackEdit change) =>
      transaction(() async {
        final now = DateTime.now().millisecondsSinceEpoch;
        for (final id in trackIds) {
          final old = await editFor(id);
          final merged = TrackEdit(
            title: change.title ?? old?.title,
            artist: change.artist ?? old?.artist,
            album: change.album ?? old?.album,
            albumArtist: change.albumArtist ?? old?.albumArtist,
            genre: change.genre ?? old?.genre,
            artPath: change.artPath ?? old?.artPath,
          );
          await into(trackEdits).insertOnConflictUpdate(
            TrackEditsCompanion.insert(
              trackId: id,
              title: Value(merged.title),
              artist: Value(merged.artist),
              album: Value(merged.album),
              albumArtist: Value(merged.albumArtist),
              genre: Value(merged.genre),
              artPath: Value(merged.artPath),
              updatedAtMs: now,
            ),
          );
          final row = await (select(
            tracks,
          )..where((t) => t.id.equals(id))).getSingleOrNull();
          if (row == null) continue;
          // The row already shows earlier edits; layer this change on top.
          final shown = applyEdit(_infoOf(row), change);
          await (update(tracks)..where((t) => t.id.equals(id))).write(
            TracksCompanion(
              title: Value(shown.title),
              artist: Value(shown.artist),
              album: Value(shown.album),
              albumArtist: Value(shown.albumArtist),
              genre: Value(shown.genre),
              albumKey: Value(albumKeyFor(shown)),
              artistKey: Value(artistKeyFor(shown)),
              artOverride: Value(coverOrNull(merged.artPath)),
              updatedAtMs: Value(now),
            ),
          );
        }
      });

  /// Drops the edits; the next scan restores the file's own tags (mtime 0
  /// forces a re-read of just these rows).
  Future<void> resetEdits(List<String> trackIds) => transaction(() async {
    await (delete(trackEdits)..where((e) => e.trackId.isIn(trackIds))).go();
    await (update(tracks)..where((t) => t.id.isIn(trackIds))).write(
      const TracksCompanion(dateModifiedMs: Value(0), artOverride: Value(null)),
    );
  });

  // ---------------------------------------------------------- album covers

  /// An album's own cover. Separate from song covers: changing it never
  /// changes what its songs show.
  Stream<String?> watchAlbumCover(String albumKey) =>
      (select(keyValues)
            ..where((k) => k.key.equals('$kAlbumCoverPrefix$albumKey')))
          .watchSingleOrNull()
          .map((k) => k?.value);

  Future<String?> albumCover(String albumKey) =>
      getValue('$kAlbumCoverPrefix$albumKey');

  Future<void> setAlbumCover(String albumKey, String path) =>
      setValue('$kAlbumCoverPrefix$albumKey', path);

  Future<void> clearAlbumCover(String albumKey) => (delete(
    keyValues,
  )..where((k) => k.key.equals('$kAlbumCoverPrefix$albumKey'))).go();

  // ---------------------------------------------------------------- genres

  /// Genre → visible tracks. A song with "Pop, Gym" appears under both.
  /// Computed in Dart (splitting comma lists); cheap even for 10k songs.
  Stream<Map<String, List<Track>>> watchGenres() => watchSongs().map((songs) {
    final tracksByKey = <String, List<Track>>{};
    final spellings = <String, Map<String, int>>{};
    for (final s in songs) {
      for (final g in splitGenres(s.genre)) {
        final key = g.toLowerCase();
        (tracksByKey[key] ??= []).add(s);
        final counts = spellings[key] ??= {};
        counts[g] = (counts[g] ?? 0) + 1;
      }
    }
    final keys = tracksByKey.keys.toList()..sort();
    return {
      for (final k in keys) _bestSpelling(spellings[k]!): tracksByKey[k]!,
    };
  });

  /// All genre names in use, for suggestions in the edit screen.
  Future<List<String>> allGenres() async {
    final rows =
        await (selectOnly(tracks, distinct: true)
              ..addColumns([tracks.genre])
              ..where(tracks.missing.equals(false)))
            .map((r) => r.read(tracks.genre) ?? '')
            .get();
    final seen = <String, String>{};
    for (final r in rows) {
      for (final g in splitGenres(r)) {
        seen.putIfAbsent(g.toLowerCase(), () => g);
      }
    }
    return seen.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }
}

TrackEdit _toEdit(TrackEditRow e) => TrackEdit(
  title: e.title,
  artist: e.artist,
  album: e.album,
  albumArtist: e.albumArtist,
  genre: e.genre,
  artPath: e.artPath,
);

TrackInfo _infoOf(Track r) => TrackInfo(
  sourceId: r.sourceId,
  uri: r.uri,
  folder: r.folder,
  fileName: r.fileName,
  title: r.title,
  artist: r.artist,
  album: r.album,
  albumArtist: r.albumArtist,
  albumSourceId: r.albumSourceId,
  durationMs: r.durationMs,
  sizeBytes: r.sizeBytes,
  mimeType: r.mimeType,
  dateAddedMs: r.dateAddedMs,
  dateModifiedMs: r.dateModifiedMs,
  trackNumber: r.trackNumber,
  discNumber: r.discNumber,
  year: r.year,
  genre: r.genre,
);

/// Most used spelling of a genre; ties go to the capitalised one ("Gym").
String _bestSpelling(Map<String, int> counts) {
  int score(MapEntry<String, int> e) =>
      e.value * 2 + (e.key[0] == e.key[0].toUpperCase() ? 1 : 0);
  return counts.entries.reduce((a, b) => score(b) > score(a) ? b : a).key;
}
