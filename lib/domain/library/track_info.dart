/// Metadata for one audio file as reported by the platform scanner.
///
/// Pure Dart (no Flutter imports) so it can be unit-tested and reused on
/// desktop/web later. `sourceId` is the platform's own id (e.g. `ms:1234` for
/// an Android MediaStore row) and may change when a file is moved.
class TrackInfo {
  const TrackInfo({
    required this.sourceId,
    required this.uri,
    required this.folder,
    required this.fileName,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumArtist,
    required this.albumSourceId,
    required this.durationMs,
    required this.sizeBytes,
    required this.mimeType,
    required this.dateAddedMs,
    required this.dateModifiedMs,
    this.trackNumber,
    this.discNumber,
    this.year,
    this.genre = '',
  });

  final String sourceId;
  final String uri;
  final String folder;
  final String fileName;
  final String title;
  final String artist;
  final String album;
  final String albumArtist;
  final String albumSourceId;
  final int durationMs;
  final int sizeBytes;
  final String mimeType;
  final int dateAddedMs;
  final int dateModifiedMs;
  final int? trackNumber;
  final int? discNumber;
  final int? year;
  final String genre;

  /// Identity that survives a file move: same tags, same length, same size.
  /// Duration is rounded to whole seconds because some scanners differ by a
  /// few ms after a re-index.
  String get fingerprint =>
      '${title.toLowerCase()}|${artist.toLowerCase()}|${album.toLowerCase()}|'
      '${(durationMs / 1000).round()}|$sizeBytes';
}

/// Tiny "has this file changed?" summary used for the cheap first pass of a
/// rescan, so full metadata is only fetched for new/changed rows.
class TrackStamp {
  const TrackStamp(this.sourceId, this.dateModifiedMs, this.sizeBytes);
  final String sourceId;
  final int dateModifiedMs;
  final int sizeBytes;
}

/// User overrides; null means "keep the file's value".
class TrackEdit {
  const TrackEdit({
    this.title,
    this.artist,
    this.album,
    this.albumArtist,
    this.genre,
    this.artPath,
  });
  final String? title;
  final String? artist;
  final String? album;
  final String? albumArtist;
  final String? genre;
  final String? artPath;

  bool get isEmpty =>
      title == null &&
      artist == null &&
      album == null &&
      albumArtist == null &&
      genre == null &&
      artPath == null;
}

/// The values Spindle shows: file tags with the user's edits on top.
/// (Fingerprints stay based on the raw file so move detection still works.)
TrackInfo applyEdit(TrackInfo t, TrackEdit? e) {
  if (e == null || e.isEmpty) return t;
  return TrackInfo(
    sourceId: t.sourceId,
    uri: t.uri,
    folder: t.folder,
    fileName: t.fileName,
    title: e.title ?? t.title,
    artist: e.artist ?? t.artist,
    album: e.album ?? t.album,
    albumArtist: e.albumArtist ?? t.albumArtist,
    albumSourceId: t.albumSourceId,
    durationMs: t.durationMs,
    sizeBytes: t.sizeBytes,
    mimeType: t.mimeType,
    dateAddedMs: t.dateAddedMs,
    dateModifiedMs: t.dateModifiedMs,
    trackNumber: t.trackNumber,
    discNumber: t.discNumber,
    year: t.year,
    genre: e.genre ?? t.genre,
  );
}

/// "Pop; Gym / rainy day" → [Pop, Gym, rainy day]. Case-insensitive de-dupe,
/// first spelling wins. Separators: , ; / |
List<String> splitGenres(String raw) {
  final seen = <String>{};
  final out = <String>[];
  for (final part in raw.split(RegExp(r'[,;/|]'))) {
    final g = part.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (g.isEmpty || !seen.add(g.toLowerCase())) continue;
    out.add(g);
  }
  return out;
}

String joinGenres(Iterable<String> genres) => genres.join(', ');
