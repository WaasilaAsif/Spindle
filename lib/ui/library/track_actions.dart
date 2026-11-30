import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db/database.dart';
import '../../player/player_providers.dart';

/// Tap = play this list from here. Long-press = queue options.
void playFrom(WidgetRef ref, List<Track> list, int index) =>
    ref.read(playerControllerProvider).playTracks(list, index);

void showTrackActions(BuildContext context, WidgetRef ref, Track track) {
  final player = ref.read(playerControllerProvider);
  void done(String msg) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(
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
            leading: const Icon(Icons.playlist_play_rounded),
            title: const Text('Play next'),
            onTap: () {
              Navigator.pop(sheet);
              player.playNext(track);
              done('Playing next');
            },
          ),
          ListTile(
            leading: const Icon(Icons.queue_music_rounded),
            title: const Text('Add to queue'),
            onTap: () {
              Navigator.pop(sheet);
              player.addToQueue(track);
              done('Added to queue');
            },
          ),
        ],
      ),
    ),
  );
}
