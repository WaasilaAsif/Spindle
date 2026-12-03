// M3U / M3U8 playlists: build, parse, and match entries to library tracks.
// Pure Dart, unit-tested.

/// One playlist line: a file path plus optional #EXTINF info.
class M3uEntry {
  const M3uEntry({
    required this.path,
    this.title = '',
    this.artist = '',
    this.durationSec,
  });
  final String path;
  final String title;
  final String artist;
  final int? durationSec;
}

/// Where Android's primary shared storage lives; MediaStore's relative paths
/// ("Music/Album/") hang off this.
const primaryStorage = '/storage/emulated/0/';

/// Writes an extended M3U8 (UTF-8) playlist with absolute paths, which most
/// players on the phone and on a PC with the phone mounted understand.
String buildM3u8(List<M3uEntry> entries, {String? name}) {
  final b = StringBuffer('#EXTM3U\n');
  if (name != null && name.isNotEmpty) b.write('#PLAYLIST:$name\n');
  for (final e in entries) {
    final who = [
      e.artist,
      e.title,
    ].where((s) => s.trim().isNotEmpty).join(' - ');
    // Commas end the duration field, newlines would break the line format.
    b.write('#EXTINF:${e.durationSec ?? -1},${_oneLine(who)}\n');
    b.write('${_oneLine(e.path)}\n');
  }
  return b.toString();
}

String _oneLine(String s) => s.replaceAll(RegExp(r'[\r\n]+'), ' ');

/// Reads M3U/M3U8 text. Tolerates a BOM, CRLF, blank lines, unknown
/// directives, file:// URLs and Windows paths.
List<M3uEntry> parseM3u(String text) {
  final out = <M3uEntry>[];
  String title = '', artist = '';
  int? duration;
  for (var line in text.replaceFirst('﻿', '').split(RegExp(r'\r?\n'))) {
    line = line.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#')) {
      if (line.toUpperCase().startsWith('#EXTINF:')) {
        final body = line.substring(8);
        final comma = body.indexOf(',');
        final head = comma < 0 ? body : body.substring(0, comma);
        // "#EXTINF:123 tvg-id=..." — duration is the first number.
        duration = int.tryParse(head.trim().split(' ').first);
        if (duration != null && duration < 0) duration = null;
        final info = comma < 0 ? '' : body.substring(comma + 1).trim();
        final dash = info.indexOf(' - ');
        if (dash < 0) {
          title = info;
          artist = '';
        } else {
          artist = info.substring(0, dash).trim();
          title = info.substring(dash + 3).trim();
        }
      }
      continue;
    }
    out.add(
      M3uEntry(
        path: _cleanPath(line),
        title: title,
        artist: artist,
        durationSec: duration,
      ),
    );
    title = '';
    artist = '';
    duration = null;
  }
  return out;
}

String _cleanPath(String p) {
  var s = p;
  if (s.toLowerCase().startsWith('file://')) {
    s = s.substring(7);
    try {
      s = Uri.decodeFull(s);
    } on ArgumentError {
      // Not valid percent-encoding: keep as is.
    }
  }
  return s.replaceAll(r'\', '/');
}

/// What the matcher needs to know about a library track.
class MatchCandidate {
  const MatchCandidate({
    required this.id,
    required this.folder,
    required this.fileName,
    required this.title,
    required this.artist,
  });
  final String id;

  /// MediaStore relative path, e.g. "Music/Alan Walker/".
  final String folder;
  final String fileName;
  final String title;
  final String artist;
}

/// For each entry, the id of the best-matching track, or null.
///
/// Playlists made elsewhere rarely have paths that match exactly (another
/// phone, a PC drive letter, an SD card), so we try, in order:
/// 1. the longest matching path tail (folder/file), at least the file name,
///    as long as only one track wins;
/// 2. EXTINF "artist - title" (or title alone if unique).
List<String?> matchEntries(
  List<M3uEntry> entries,
  List<MatchCandidate> library,
) {
  final byFile = <String, List<MatchCandidate>>{};
  final byTitle = <String, List<MatchCandidate>>{};
  for (final c in library) {
    (byFile[c.fileName.toLowerCase()] ??= []).add(c);
    (byTitle[_norm(c.title)] ??= []).add(c);
  }

  String? byPath(M3uEntry e) {
    final parts = e.path
        .toLowerCase()
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;
    final same = byFile[parts.last];
    if (same == null) return null;
    if (same.length == 1) return same.single.id;
    // Several files share the name: prefer the one with the most matching
    // parent folders.
    var best = <MatchCandidate>[];
    var bestDepth = -1;
    for (final c in same) {
      final folders = c.folder
          .toLowerCase()
          .split('/')
          .where((s) => s.isNotEmpty)
          .toList();
      var depth = 0;
      while (depth < folders.length &&
          depth < parts.length - 1 &&
          folders[folders.length - 1 - depth] ==
              parts[parts.length - 2 - depth]) {
        depth++;
      }
      if (depth > bestDepth) {
        bestDepth = depth;
        best = [c];
      } else if (depth == bestDepth) {
        best.add(c);
      }
    }
    return best.length == 1 ? best.single.id : null;
  }

  String? byInfo(M3uEntry e) {
    if (e.title.isEmpty) return null;
    final same = byTitle[_norm(e.title)];
    if (same == null) return null;
    if (e.artist.isNotEmpty) {
      final a = _norm(e.artist);
      final hit = same.where((c) => _norm(c.artist) == a).toList();
      if (hit.length == 1) return hit.single.id;
    }
    return same.length == 1 ? same.single.id : null;
  }

  return [for (final e in entries) byPath(e) ?? byInfo(e)];
}

String _norm(String s) => s.trim().toLowerCase();

/// A safe file name for an exported playlist.
String playlistFileName(String name) {
  final clean = name.replaceAll(RegExp(r'[\\/:*?"<>|]+'), ' ').trim();
  return '${clean.isEmpty ? 'Playlist' : clean}.m3u8';
}
