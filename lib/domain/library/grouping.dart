import 'track_info.dart';

/// Grouping rules for library views. Kept pure so they're testable and the
/// same on every platform.

String _norm(String s) => s.trim().toLowerCase();

/// Albums group by (album name, album artist). Files without an album-artist
/// tag fall back to their folder — so a compilation ripped into one folder
/// stays one album instead of splitting per track artist.
String albumKeyFor(TrackInfo t) {
  if (t.album.trim().isEmpty) return 'folder:${_norm(t.folder)}';
  final owner = t.albumArtist.trim().isNotEmpty
      ? 'aa:${_norm(t.albumArtist)}'
      : 'dir:${_norm(t.folder)}';
  return '${_norm(t.album)}|$owner';
}

/// Artists group by the album artist when present (so "feat." guests don't
/// create dozens of one-song artists), else the track artist.
String artistKeyFor(TrackInfo t) {
  final a = t.albumArtist.trim().isNotEmpty ? t.albumArtist : t.artist;
  return _norm(a);
}

String displayArtist(TrackInfo t) =>
    t.albumArtist.trim().isNotEmpty ? t.albumArtist.trim() : t.artist.trim();
