import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/collection_providers.dart';
import '../../app/providers.dart';
import '../../data/db/collections.dart';
import '../../data/db/database.dart';
import '../../player/player_providers.dart';
import '../../theme/tokens.dart';
import '../common/dialogs.dart';
import '../common/format.dart';
import '../common/insets.dart';
import '../library/track_actions.dart';
import '../library/track_tile.dart';

/// Shows a user playlist ([playlistId]) or a smart list ([smart]).
class CollectionScreen extends ConsumerWidget {
  const CollectionScreen.playlist({super.key, required String this.playlistId})
    : smart = null;
  const CollectionScreen.smart({super.key, required SmartList this.smart})
    : playlistId = null;

  final String? playlistId;
  final SmartList? smart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final isPlaylist = playlistId != null;

    final List<PlaylistItem> items;
    final String title;
    if (isPlaylist) {
      items = ref.watch(playlistItemsProvider(playlistId!)).value ?? const [];
      title = ref.watch(playlistProvider(playlistId!)).value?.name ?? '';
    } else {
      final tracks = ref.watch(smart!.provider).value ?? const <Track>[];
      items = [for (final tr in tracks) PlaylistItem(tr.id, tr)];
      title = smart!.title;
    }
    final tracks = [for (final i in items) i.track];
    final totalMs = tracks.fold<int>(0, (a, b) => a + b.durationMs);

    Future<void> play({required bool shuffle}) async {
      if (tracks.isEmpty) return;
      final handler = await ref.read(audioHandlerProvider.future);
      await handler.setShuffleMode(
        shuffle ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
      );
      await ref.read(playerControllerProvider).playTracks(tracks, 0);
    }

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: text.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tracks.isEmpty
                ? (smart?.subtitle ?? 'Empty playlist')
                : '${plural(tracks.length, 'song')} · ${formatDuration(totalMs)}',
            style: text.labelSmall,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              FilledButton.icon(
                onPressed: tracks.isEmpty ? null : () => play(shuffle: false),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Play'),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: tracks.isEmpty ? null : () => play(shuffle: true),
                icon: const Icon(Icons.shuffle_rounded),
                label: const Text('Shuffle'),
              ),
            ],
          ),
        ],
      ),
    );

    Widget tile(int i) => TrackTile(
      key: ValueKey(items[i].entryId),
      track: tracks[i],
      onTap: () => playFrom(ref, tracks, i),
      onLongPress: () => showTrackActions(
        context,
        ref,
        tracks[i],
        onRemoveFromPlaylist: isPlaylist
            ? () => ref
                  .read(databaseProvider)
                  .removeFromPlaylist(playlistId!, items[i].entryId)
            : null,
      ),
    );

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (isPlaylist)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'rename'
                  ? _rename(context, ref, title)
                  : _delete(context, ref, title),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'delete', child: Text('Delete playlist')),
              ],
            ),
        ],
      ),
      body: isPlaylist
          // Playlists: drag to reorder, swipe left to remove.
          ? ReorderableListView.builder(
              header: header,
              padding: EdgeInsets.only(bottom: bottomInset(context)),
              itemCount: items.length,
              onReorderItem: (from, to) => ref
                  .read(databaseProvider)
                  .movePlaylistEntry(playlistId!, from, to),
              itemBuilder: (context, i) => Dismissible(
                key: ValueKey('d-${items[i].entryId}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: t.accent.withValues(alpha: 0.15),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  child: Icon(Icons.remove_circle_outline, color: t.accent),
                ),
                onDismissed: (_) => ref
                    .read(databaseProvider)
                    .removeFromPlaylist(playlistId!, items[i].entryId),
                child: SizedBox(height: t.rowHeight, child: tile(i)),
              ),
            )
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: header),
                SliverFixedExtentList(
                  itemExtent: t.rowHeight,
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => tile(i),
                    childCount: items.length,
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(height: bottomInset(context)),
                ),
              ],
            ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final name = await promptText(
      context,
      title: 'Rename playlist',
      action: 'Save',
      initial: current,
    );
    if (name != null) {
      await ref.read(databaseProvider).renamePlaylist(playlistId!, name);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, String name) async {
    final ok = await confirm(
      context,
      title: 'Delete "$name"?',
      body: 'The playlist is removed. Your music files are not touched.',
      action: 'Delete',
    );
    if (!ok) return;
    await ref.read(databaseProvider).deletePlaylist(playlistId!);
    if (context.mounted) context.pop();
  }
}
