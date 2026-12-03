import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/collection_providers.dart';
import '../../app/providers.dart';
import '../../data/db/collections.dart';
import '../../app/router.dart';
import '../../theme/tokens.dart';
import '../common/dialogs.dart';
import '../common/format.dart';
import '../common/insets.dart';
import 'm3u_flows.dart';

const smartIcons = {
  SmartList.favorites: Icons.favorite_rounded,
  SmartList.recent: Icons.fiber_new_rounded,
  SmartList.mostPlayed: Icons.trending_up_rounded,
};

Future<void> createPlaylistFlow(BuildContext context, WidgetRef ref) async {
  final name = await promptText(
    context,
    title: 'New playlist',
    action: 'Create',
    hint: 'Playlist name',
  );
  if (name == null) return;
  final id = await ref.read(databaseProvider).createPlaylist(name);
  if (context.mounted) context.push(playlistRoute(id));
}

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final lists = ref.watch(playlistsProvider).value ?? const [];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: bottomInset(context)),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text('Playlists', style: text.headlineLarge),
            ),
            for (final s in SmartList.values)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: _IconSquare(icon: smartIcons[s]!, color: t.accent),
                title: Text(s.title),
                subtitle: Text(s.subtitle),
                onTap: () => context.push(smartRoute(s)),
              ),
            const SizedBox(height: 8),
            const Divider(indent: 20, endIndent: 20),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: _IconSquare(icon: Icons.add_rounded, color: t.inkMuted),
              title: const Text('New playlist'),
              onTap: () => createPlaylistFlow(context, ref),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: _IconSquare(
                icon: Icons.file_open_outlined,
                color: t.inkMuted,
              ),
              title: const Text('Import playlist file'),
              subtitle: const Text('.m3u or .m3u8 from another app or PC'),
              onTap: () => importPlaylistFlow(context, ref),
            ),
            for (final p in lists)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: _IconSquare(
                  icon: Icons.queue_music_rounded,
                  color: t.inkMuted,
                ),
                title: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(plural(p.trackCount, 'song')),
                onTap: () => context.push(playlistRoute(p.id)),
              ),
            if (lists.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Text(
                  'Tip: long-press any song → "Add to playlist…".',
                  style: text.bodyMedium,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _IconSquare extends StatelessWidget {
  const _IconSquare({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      child: Icon(icon, color: color),
    );
  }
}
