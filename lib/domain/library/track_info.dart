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
