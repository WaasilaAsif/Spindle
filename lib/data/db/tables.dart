import 'package:drift/drift.dart';

/// Every indexed audio file. `id` is ours (UUID) and never changes;
/// `sourceId` is the platform's id (`ms:1234`) and can change on a file move.
@TableIndex(name: 'idx_tracks_source', columns: {#sourceId})
@TableIndex(name: 'idx_tracks_album', columns: {#albumKey})
@TableIndex(name: 'idx_tracks_artist', columns: {#artistKey})
@TableIndex(name: 'idx_tracks_folder', columns: {#folder})
@TableIndex(name: 'idx_tracks_fingerprint', columns: {#fingerprint})
class Tracks extends Table {
  TextColumn get id => text()();
  TextColumn get sourceId => text()();
  TextColumn get uri => text()();
  TextColumn get folder => text()();
  TextColumn get fileName => text()();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  TextColumn get album => text()();
  TextColumn get albumArtist => text()();
  TextColumn get albumSourceId => text()();

  /// Grouping keys, precomputed so library views are simple indexed GROUP BYs.
  TextColumn get albumKey => text()();
  TextColumn get artistKey => text()();

  IntColumn get durationMs => integer()();
  IntColumn get sizeBytes => integer()();
  TextColumn get mimeType => text()();
  IntColumn get dateAddedMs => integer()();
  IntColumn get dateModifiedMs => integer()();
  IntColumn get trackNumber => integer().nullable()();
  IntColumn get discNumber => integer().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get fingerprint => text()();

  /// File vanished; row kept so playlists/stats re-link if it reappears.
  BoolColumn get missing => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Small key/value store for settings and scanner state.
class KeyValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Folders the user hid from the library (e.g. WhatsApp voice notes).
class ExcludedFolders extends Table {
  TextColumn get folder => text()();
  IntColumn get addedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {folder};
}

/// User playlists. UUID ids + updatedAt so they can sync in phase 2.
class Playlists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// One row per song in a playlist. Entries have their own id so the same
/// song can appear twice; `position` orders them.
@TableIndex(name: 'idx_entries_playlist', columns: {#playlistId, #position})
class PlaylistEntries extends Table {
  TextColumn get id => text()();
  TextColumn get playlistId => text()();
  TextColumn get trackId => text()();
  IntColumn get position => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class Favorites extends Table {
  TextColumn get trackId => text()();
  IntColumn get addedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {trackId};
}

/// Local listening stats (never leave the device).
class PlayStats extends Table {
  TextColumn get trackId => text()();
  IntColumn get playCount => integer()();
  IntColumn get lastPlayedMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {trackId};
}
