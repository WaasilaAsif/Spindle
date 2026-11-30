import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/library/playlist_logic.dart';
import '../../domain/stats/rewind.dart';
import 'database.dart';

class PlaylistRow {
  const PlaylistRow({
    required this.id,
    required this.name,
    required this.trackCount,
  });
  final String id;
  final String name;
  final int trackCount;
}

/// A song inside a playlist: the entry id is what you remove/reorder.
class PlaylistItem {
  const PlaylistItem(this.entryId, this.track);
  final String entryId;
  final Track track;
}

const _uuid = Uuid();
int _now() => DateTime.now().millisecondsSinceEpoch;

/// Playlists, favourites, smart lists and search.
///
/// Dart note: an `extension` adds methods to an existing class without
/// subclassing — same idea as Kotlin extension functions.
extension Collections on AppDatabase {
  // -------------------------------------------------------------- playlists

  Stream<List<PlaylistRow>> watchPlaylists() =>
      customSelect(
        'SELECT p.id, p.name, '
        '(SELECT COUNT(*) FROM playlist_entries e '
        '   JOIN tracks t ON t.id = e.track_id AND t.missing = 0 '
        '  WHERE e.playlist_id = p.id) AS n '
        'FROM playlists p ORDER BY p.updated_at_ms DESC',
        readsFrom: {playlists, playlistEntries, tracks},
      ).watch().map(
        (rows) => [
          for (final r in rows)
            PlaylistRow(
              id: r.read<String>('id'),
              name: r.read<String>('name'),
              trackCount: r.read<int>('n'),
            ),
        ],
      );

  Stream<Playlist?> watchPlaylist(String id) =>
      (select(playlists)..where((p) => p.id.equals(id))).watchSingleOrNull();

  Future<String> createPlaylist(String rawName) async {
    final names = await select(playlists).map((p) => p.name).get();
    final id = _uuid.v4();
    final now = _now();
    await into(playlists).insert(
      PlaylistsCompanion.insert(
        id: id,
        name: cleanPlaylistName(rawName, names),
        createdAtMs: now,
        updatedAtMs: now,
      ),
    );
    return id;
  }

  Future<void> renamePlaylist(String id, String rawName) async {
    final names = await (select(
      playlists,
    )..where((p) => p.id.equals(id).not())).map((p) => p.name).get();
    await (update(playlists)..where((p) => p.id.equals(id))).write(
      PlaylistsCompanion(
        name: Value(cleanPlaylistName(rawName, names)),
        updatedAtMs: Value(_now()),
      ),
    );
  }

  Future<void> deletePlaylist(String id) => transaction(() async {
    await (delete(playlistEntries)..where((e) => e.playlistId.equals(id))).go();
    await (delete(playlists)..where((p) => p.id.equals(id))).go();
  });

  Stream<List<PlaylistItem>> watchPlaylistItems(String playlistId) {
    final q =
        select(playlistEntries).join([
            innerJoin(tracks, tracks.id.equalsExp(playlistEntries.trackId)),
          ])
          ..where(
            playlistEntries.playlistId.equals(playlistId) &
                tracks.missing.equals(false),
          )
          ..orderBy([OrderingTerm(expression: playlistEntries.position)]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          PlaylistItem(r.readTable(playlistEntries).id, r.readTable(tracks)),
      ],
    );
  }

  Future<void> addToPlaylist(String playlistId, List<String> trackIds) =>
      transaction(() async {
        final maxPos = playlistEntries.position.max();
        final last =
            await (selectOnly(playlistEntries)
                  ..addColumns([maxPos])
                  ..where(playlistEntries.playlistId.equals(playlistId)))
                .map((r) => r.read(maxPos))
                .getSingle();
        var pos = (last ?? -1) + 1;
        final now = _now();
        await batch((b) {
          for (final t in trackIds) {
            b.insert(
              playlistEntries,
              PlaylistEntriesCompanion.insert(
                id: _uuid.v4(),
                playlistId: playlistId,
                trackId: t,
                position: pos++,
                updatedAtMs: now,
              ),
            );
          }
        });
        await _touch(playlistId, now);
      });

  Future<void> removeFromPlaylist(String playlistId, String entryId) async {
    await (delete(playlistEntries)..where((e) => e.id.equals(entryId))).go();
    await _touch(playlistId, _now());
  }

  /// Moves an entry (indices as shown in the list) and renumbers positions.
  Future<void> movePlaylistEntry(String playlistId, int from, int to) =>
      transaction(() async {
        final ids =
            await (select(playlistEntries)
                  ..where((e) => e.playlistId.equals(playlistId))
                  ..orderBy([(e) => OrderingTerm(expression: e.position)]))
                .map((e) => e.id)
                .get();
        final ordered = moveItem(ids, from, to);
        final now = _now();
        await batch((b) {
          for (var i = 0; i < ordered.length; i++) {
            b.update(
              playlistEntries,
              PlaylistEntriesCompanion(
                position: Value(i),
                updatedAtMs: Value(now),
              ),
              where: (e) => e.id.equals(ordered[i]),
            );
          }
        });
        await _touch(playlistId, now);
      });

  Future<void> _touch(String playlistId, int now) =>
      (update(playlists)..where((p) => p.id.equals(playlistId))).write(
        PlaylistsCompanion(updatedAtMs: Value(now)),
      );

  // -------------------------------------------------------------- favourites

  Stream<bool> watchIsFavorite(String trackId) =>
      (select(favorites)..where((f) => f.trackId.equals(trackId)))
          .watchSingleOrNull()
          .map((f) => f != null);

  Future<void> toggleFavorite(String trackId) => transaction(() async {
    final n = await (delete(
      favorites,
    )..where((f) => f.trackId.equals(trackId))).go();
    if (n == 0) {
      await into(
        favorites,
      ).insert(FavoritesCompanion.insert(trackId: trackId, addedAtMs: _now()));
    }
  });

  Stream<List<Track>> watchFavorites() {
    final q =
        select(
            tracks,
          ).join([innerJoin(favorites, favorites.trackId.equalsExp(tracks.id))])
          ..where(tracks.missing.equals(false))
          ..orderBy([OrderingTerm.desc(favorites.addedAtMs)]);
    return q.watch().map((rows) => [for (final r in rows) r.readTable(tracks)]);
  }

  // ------------------------------------------------------------- smart lists

  Stream<List<Track>> watchRecentlyAdded({int limit = 100}) =>
      (select(tracks)
            ..where((t) => t.missing.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.dateAddedMs)])
            ..limit(limit))
          .watch();

  Stream<List<Track>> watchMostPlayed({int limit = 100}) {
    final q =
        select(
            tracks,
          ).join([innerJoin(playStats, playStats.trackId.equalsExp(tracks.id))])
          ..where(
            tracks.missing.equals(false) &
                playStats.playCount.isBiggerThanValue(0),
          )
          ..orderBy([
            OrderingTerm.desc(playStats.playCount),
            OrderingTerm.desc(playStats.lastPlayedMs),
          ])
          ..limit(limit);
    return q.watch().map((rows) => [for (final r in rows) r.readTable(tracks)]);
  }

  /// Recently played, most recent first (for Home → "Jump back in").
  Stream<List<Track>> watchRecentlyPlayed({int limit = 20}) {
    final q =
        select(
            tracks,
          ).join([innerJoin(playStats, playStats.trackId.equalsExp(tracks.id))])
          ..where(tracks.missing.equals(false))
          ..orderBy([OrderingTerm.desc(playStats.lastPlayedMs)])
          ..limit(limit);
    return q.watch().map((rows) => [for (final r in rows) r.readTable(tracks)]);
  }

  Future<void> recordPlay(String trackId) async {
    final now = _now();
    await customStatement(
      'INSERT INTO play_stats (track_id, play_count, last_played_ms, updated_at_ms) '
      'VALUES (?, 1, ?, ?) ON CONFLICT(track_id) DO UPDATE SET '
      'play_count = play_count + 1, last_played_ms = excluded.last_played_ms, '
      'updated_at_ms = excluded.updated_at_ms',
      [trackId, now, now],
    );
    // customStatement doesn't know which table changed; tell drift so
    // "Most played" / Home update live.
    notifyUpdates({TableUpdate.onTable(playStats, kind: UpdateKind.update)});
  }

  // ------------------------------------------------------------------ search

  /// Case-insensitive substring match on title, artist and album. Every word
  /// must match somewhere, so "beat abbey" finds Abbey Road by The Beatles.
  Future<List<Track>> searchTracks(String query, {int limit = 200}) {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return Future.value(const []);
    final q = select(tracks)..where((t) => t.missing.equals(false));
    for (final w in words) {
      final pattern = '%$w%';
      q.where(
        (t) =>
            t.title.lower().like(pattern) |
            t.artist.lower().like(pattern) |
            t.album.lower().like(pattern) |
            t.albumArtist.lower().like(pattern),
      );
    }
    q
      ..orderBy([
        (t) => OrderingTerm(expression: t.title.collate(Collate.noCase)),
      ])
      ..limit(limit);
    return q.get();
  }

  // ------------------------------------------------------------------ rewind

  Future<void> recordListen(String trackId, int startedAtMs, int listenedMs) =>
      into(playEvents).insert(
        PlayEventsCompanion.insert(
          id: _uuid.v4(),
          trackId: trackId,
          startedAtMs: startedAtMs,
          listenedMs: listenedMs,
        ),
      );

  /// Listening sessions since [sinceMs], with each track's current
  /// (edited) metadata. Sessions of deleted files are still counted.
  Stream<List<ListenEvent>> watchListenEvents(int sinceMs) {
    final q = select(playEvents).join([
      innerJoin(tracks, tracks.id.equalsExp(playEvents.trackId)),
    ])..where(playEvents.startedAtMs.isBiggerOrEqualValue(sinceMs));
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          _event(r.readTable(playEvents), r.readTable(tracks)),
      ],
    );
  }
}

ListenEvent _event(PlayEvent e, Track t) => ListenEvent(
  trackId: t.id,
  title: t.title,
  artist: t.albumArtist.isNotEmpty ? t.albumArtist : t.artist,
  album: t.album,
  genre: t.genre,
  uri: t.uri,
  albumSourceId: t.albumSourceId,
  durationMs: t.durationMs,
  startedAtMs: e.startedAtMs,
  listenedMs: e.listenedMs,
);
