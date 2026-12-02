import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../data/db/database.dart';
import '../../theme/tokens.dart';
import '../common/format.dart';
import '../common/insets.dart';
import '../widgets/art_thumb.dart';
import '../../app/router.dart';
import 'track_actions.dart';
import 'track_tile.dart';

enum _Kind { album, artist, folder, genre }

/// Detail page for an album, artist or folder: header + track list.
class TrackListScreen extends ConsumerWidget {
  const TrackListScreen.album({
    super.key,
    required String albumKey,
    required this.title,
  }) : _kind = _Kind.album,
       _key = albumKey;
  const TrackListScreen.artist({
    super.key,
    required String artistKey,
    required this.title,
  }) : _kind = _Kind.artist,
       _key = artistKey;
  TrackListScreen.folder({super.key, required String path})
    : _kind = _Kind.folder,
      _key = path,
      title = folderName(path);
  const TrackListScreen.genre({super.key, required String name})
    : _kind = _Kind.genre,
      _key = name,
      title = name;

  final _Kind _kind;
  final String _key;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final tracks = ref.watch(switch (_kind) {
      _Kind.album => albumTracksProvider(_key),
      _Kind.artist => artistTracksProvider(_key),
      _Kind.folder => folderTracksProvider(_key),
      _Kind.genre => genreTracksProvider(_key),
    });
    final list = tracks.value ?? const <Track>[];
    final totalMs = list.fold<int>(0, (a, b) => a + b.durationMs);
    final isAlbum = _kind == _Kind.album;
    final albumCover = isAlbum
        ? ref.watch(albumCoverProvider(_key)).value
        : null;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (isAlbum && list.isNotEmpty)
            IconButton(
              tooltip: 'Edit album',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(
                editRoute([for (final t in list) t.id], albumKey: _key),
              ),
            ),
          if (_kind == _Kind.folder)
            PopupMenuButton<String>(
              onSelected: (_) => _hideFolder(context, ref),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'hide',
                  child: Text('Hide this folder from library'),
                ),
              ],
            ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (isAlbum && list.isNotEmpty) ...[
                    ArtThumb(
                      trackUri: list.first.uri,
                      albumSourceId: list.first.albumSourceId,
                      overridePath: albumCover,
                      size: 128,
                      label: title,
                      radius: t.radiusMd,
                    ),
                    const SizedBox(width: 18),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.8,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (isAlbum && list.isNotEmpty)
                          Text(
                            orUnknown(
                              list.first.albumArtist.isNotEmpty
                                  ? list.first.albumArtist
                                  : list.first.artist,
                              'Unknown artist',
                            ),
                            style: text.titleSmall?.copyWith(color: t.inkMuted),
                          ),
                        if (_kind == _Kind.folder)
                          Text(
                            _key,
                            style: text.bodySmall?.copyWith(color: t.inkFaint),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          '${plural(list.length, 'song')} · ${formatDuration(totalMs)}',
                          style: text.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: PlayShuffleButtons(tracks: list),
            ),
          ),
          SliverFixedExtentList(
            itemExtent: t.rowHeight,
            delegate: SliverChildBuilderDelegate(
              (context, i) => TrackTile(
                track: list[i],
                showArt: !isAlbum,
                leadingNumber: list[i].trackNumber ?? i + 1,
                onTap: () => playFrom(ref, list, i),
                onLongPress: () => showTrackActions(context, ref, list[i]),
              ),
              childCount: list.length,
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: bottomInset(context))),
        ],
      ),
    );
  }

  Future<void> _hideFolder(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hide this folder?'),
        content: Text(
          'Songs in "$_key" and its subfolders will be removed from your '
          'library. The files stay on your phone. You can undo this in Settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hide'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref
        .read(databaseProvider)
        .addExcludedFolder(_key, DateTime.now().millisecondsSinceEpoch);
    ref.read(indexerProvider).scan();
    if (context.mounted) context.pop();
  }
}
