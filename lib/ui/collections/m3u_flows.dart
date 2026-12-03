import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/db/collections.dart';
import '../../data/db/database.dart';
import '../../domain/library/m3u.dart';
import '../common/dialogs.dart';

/// Mime types phones use for playlist files; text as a fallback.
const _m3uTypes = [
  'audio/x-mpegurl',
  'audio/mpegurl',
  'application/x-mpegurl',
  'application/vnd.apple.mpegurl',
  'text/plain',
  'application/octet-stream',
];

void _toast(BuildContext context, String msg) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(msg)));

/// Saves [tracks] as an .m3u8 file wherever the user picks.
Future<void> exportPlaylist(
  BuildContext context,
  WidgetRef ref,
  String name,
  List<Track> tracks,
) async {
  final text = buildM3u8([
    for (final t in tracks)
      M3uEntry(
        path: _absolutePath(t.folder, t.fileName),
        title: t.title,
        artist: t.artist,
        durationSec: t.durationMs ~/ 1000,
      ),
  ], name: name);
  try {
    final saved = await ref
        .read(documentsApiProvider)
        .saveTextDocument(playlistFileName(name), 'audio/x-mpegurl', text);
    if (saved && context.mounted) _toast(context, 'Saved "$name"');
  } catch (e) {
    if (context.mounted) _toast(context, 'Could not save the playlist: $e');
  }
}

/// Library folders are relative ("Music/X"), or "[volume]/Music/X" on an
/// SD card, whose mount point is `/storage/VOLUME-ID/`.
String _absolutePath(String folder, String file) {
  final sd = RegExp(r'^\[([^\]]+)\]/?(.*)$').firstMatch(folder);
  if (sd != null) {
    return '/storage/${sd.group(1)!.toUpperCase()}/'
        '${_joinPath(sd.group(2)!, file)}';
  }
  return primaryStorage + _joinPath(folder, file);
}

String _joinPath(String folder, String file) =>
    folder.isEmpty || folder.endsWith('/') ? '$folder$file' : '$folder/$file';

/// Picks an .m3u/.m3u8 file, matches its songs to the library and creates a
/// playlist from the ones found.
Future<void> importPlaylistFlow(BuildContext context, WidgetRef ref) async {
  final String? text;
  try {
    text = await ref.read(documentsApiProvider).openTextDocument(_m3uTypes);
  } catch (e) {
    if (context.mounted) _toast(context, 'Could not open the file: $e');
    return;
  }
  if (text == null || !context.mounted) return; // cancelled

  final entries = parseM3u(text);
  if (entries.isEmpty) {
    _toast(context, 'No songs found in that file.');
    return;
  }
  final db = ref.read(databaseProvider);
  final songs = await db.watchSongs().first;
  final ids = matchEntries(entries, [
    for (final s in songs)
      MatchCandidate(
        id: s.id,
        folder: s.folder,
        fileName: s.fileName,
        title: s.title,
        artist: s.artist,
      ),
  ]).nonNulls.toList();
  if (!context.mounted) return;
  if (ids.isEmpty) {
    _toast(
      context,
      'None of the ${entries.length} songs are in your library on this phone.',
    );
    return;
  }

  final suggested = RegExp(
    r'^#PLAYLIST:(.+)$',
    multiLine: true,
  ).firstMatch(text)?.group(1)?.trim();
  final name = await promptText(
    context,
    title: 'Import playlist',
    action: 'Import',
    initial: suggested ?? '',
    hint: 'Playlist name',
  );
  if (name == null) return;
  final id = await db.createPlaylist(name);
  await db.addToPlaylist(id, ids);
  if (!context.mounted) return;
  final missed = entries.length - ids.length;
  _toast(
    context,
    missed == 0
        ? 'Imported all ${ids.length} songs'
        : 'Imported ${ids.length} of ${entries.length} songs '
              '($missed not on this phone)',
  );
  context.push(playlistRoute(id));
}
