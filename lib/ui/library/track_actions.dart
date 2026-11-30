import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/collection_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/db/collections.dart';
import '../../data/db/database.dart';
import '../../player/player_providers.dart';
import '../common/dialogs.dart';

/// Tap = play this list from here. Long-press = song options.
void playFrom(WidgetRef ref, List<Track> list, int index) =>
    ref.read(playerControllerProvider).playTracks(list, index);

void _toast(BuildContext context, String msg) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
  );

void showTrackActions(
  BuildContext context,
  WidgetRef ref,
  Track track, {
  VoidCallback? onRemoveFromPlaylist,
}) {
  final player = ref.read(playerControllerProvider);
  final db = ref.read(databaseProvider);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Consumer(
        builder: (context, ref, _) {
          final fav = ref.watch(isFavoriteProvider(track.id)).value ?? false;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  track.artist.isEmpty ? 'Unknown artist' : track.artist,
                ),
              ),
              const Divider(),
              ListTile(
                leading: Icon(
                  fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                ),
                title: Text(
                  fav ? 'Remove from favourites' : 'Add to favourites',
                ),
                onTap: () {
                  Navigator.pop(sheet);
                  db.toggleFavorite(track.id);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit info'),
                onTap: () {
                  Navigator.pop(sheet);
                  context.push(editRoute([track.id]));
                },
              ),
              ListTile(
                leading: const Icon(Icons.playlist_add_rounded),
                title: const Text('Add to playlist…'),
                onTap: () {
                  Navigator.pop(sheet);
                  showAddToPlaylist(context, ref, [track.id]);
                },
              ),
              ListTile(
                leading: const Icon(Icons.playlist_play_rounded),
                title: const Text('Play next'),
                onTap: () {
                  Navigator.pop(sheet);
                  player.playNext(track);
                  _toast(context, 'Playing next');
                },
              ),
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: const Text('Add to queue'),
                onTap: () {
                  Navigator.pop(sheet);
                  player.addToQueue(track);
                  _toast(context, 'Added to queue');
                },
              ),
              if (onRemoveFromPlaylist != null)
                ListTile(
                  leading: const Icon(Icons.remove_circle_outline_rounded),
                  title: const Text('Remove from this playlist'),
                  onTap: () {
                    Navigator.pop(sheet);
                    onRemoveFromPlaylist();
                  },
                ),
            ],
          );
        },
      ),
    ),
  );
}

/// Pick a playlist (or create one) and append [trackIds] to it.
void showAddToPlaylist(
  BuildContext context,
  WidgetRef ref,
  List<String> trackIds,
) {
  final db = ref.read(databaseProvider);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: Consumer(
        builder: (context, ref, _) {
          final lists = ref.watch(playlistsProvider).value ?? const [];
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    'Add to playlist',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.add_rounded),
                  title: const Text('New playlist'),
                  onTap: () async {
                    final name = await promptText(
                      context,
                      title: 'New playlist',
                      action: 'Create',
                      hint: 'Playlist name',
                    );
                    if (name == null) return;
                    final id = await db.createPlaylist(name);
                    await db.addToPlaylist(id, trackIds);
                    if (sheet.mounted) Navigator.pop(sheet);
                    if (context.mounted) {
                      _toast(context, 'Added to new playlist');
                    }
                  },
                ),
                for (final PlaylistRow p in lists)
                  ListTile(
                    leading: const Icon(Icons.queue_music_rounded),
                    title: Text(p.name),
                    subtitle: Text('${p.trackCount} songs'),
                    onTap: () async {
                      await db.addToPlaylist(p.id, trackIds);
                      if (sheet.mounted) Navigator.pop(sheet);
                      if (context.mounted) {
                        _toast(context, 'Added to ${p.name}');
                      }
                    },
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
