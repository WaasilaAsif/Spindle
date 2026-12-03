import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/collection_providers.dart';
import '../../app/permissions.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/db/database.dart';
import '../../player/player_providers.dart';
import '../../theme/tokens.dart';
import '../collections/playlists_screen.dart';
import '../common/format.dart';
import '../common/insets.dart';
import '../library/permission_gate.dart';
import '../library/track_actions.dart';
import '../settings/greetings.dart';
import '../widgets/art_thumb.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final t = context.tokens;
    final access = ref.watch(libraryPermissionProvider);
    final songs = ref.watch(songsProvider).value;
    final greetings = ref.watch(greetingsProvider).value ?? const {};

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 8, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Long-press the greeting to change it.
                GestureDetector(
                  onLongPress: () => editGreetings(context, ref),
                  child: Text(
                    greetingFor(greetings, DateTime.now()),
                    style: text.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                if (songs != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${plural(songs.length, 'song')} on this phone',
                    style: text.labelSmall,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: Icon(Icons.tune_rounded, color: t.inkMuted),
          ),
        ],
      ),
    );

    if (access != LibraryAccess.granted) {
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              header,
              const Expanded(child: PermissionGate()),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: bottomInset(context)),
          children: [
            header,
            const _ContinueCard(),
            const _RewindCard(),
            _QuickGrid(allSongs: songs ?? const []),
            const _RecentlyPlayed(),
            const _PlaylistShelf(),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 28, 12, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
          ),
        ),
        ?action,
      ],
    ),
  );
}

/// "Continue listening" — the restored or current song, one tap to resume.
class _ContinueCard extends ConsumerWidget {
  const _ContinueCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final item = ref.watch(mediaItemProvider).value;
    final playing = ref.watch(playbackStateProvider).value?.playing ?? false;
    final handler = ref.watch(audioHandlerProvider).value;
    if (item == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: t.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(t.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => appRouter.push('/player'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ArtThumb(
                  trackUri: item.extras!['uri'] as String,
                  albumSourceId: item.extras!['albumSourceId'] as String,
                  overridePath: item.extras!['art'] as String?,
                  size: 64,
                  label: item.album ?? item.title,
                  radius: t.radiusMd,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        playing ? 'Now playing' : 'Continue listening',
                        style: text.labelMedium?.copyWith(
                          color: t.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium,
                      ),
                      Text(
                        item.artist ?? 'Unknown artist',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  tooltip: playing ? 'Pause' : 'Play',
                  iconSize: 28,
                  onPressed: () => playing ? handler?.pause() : handler?.play(),
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickGrid extends ConsumerWidget {
  const _QuickGrid({required this.allSongs});
  final List<Track> allSongs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> shuffleAll() async {
      if (allSongs.isEmpty) return;
      final h = await ref.read(audioHandlerProvider.future);
      await h.setShuffleMode(AudioServiceShuffleMode.all);
      await ref.read(playerControllerProvider).playTracks(allSongs, 0);
    }

    final tiles = [
      (Icons.shuffle_rounded, 'Shuffle all', shuffleAll),
      for (final s in SmartList.values)
        (smartIcons[s]!, s.title, () => context.push(smartRoute(s))),
      (Icons.graphic_eq_rounded, 'Sound', () => context.push('/equalizer')),
      (
        Icons.movie_filter_outlined,
        'Extract audio',
        () => context.push('/extract'),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 3.2,
        children: [
          for (final (icon, label, onTap) in tiles)
            _QuickTile(icon: icon, label: label, onTap: onTap),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(t.radiusMd),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: t.accent.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: t.accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentlyPlayed extends ConsumerWidget {
  const _RecentlyPlayed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(recentlyPlayedProvider).value ?? const [];
    if (tracks.isEmpty) return const SizedBox.shrink();
    const size = 132.0;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Jump back in'),
        SizedBox(
          // Cover + two text lines; grows with the system font size.
          height:
              size +
              6 +
              textLinesHeight(context, [text.titleSmall, text.bodySmall]),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: tracks.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              final tr = tracks[i];
              return SizedBox(
                width: size,
                child: InkWell(
                  onTap: () => playFrom(ref, tracks, i),
                  onLongPress: () => showTrackActions(context, ref, tr),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArtThumb(
                        trackUri: tr.uri,
                        albumSourceId: tr.albumSourceId,
                        overridePath: tr.artOverride,
                        size: size,
                        label: tr.album.isEmpty ? tr.title : tr.album,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                      Text(
                        tr.artist.isEmpty ? 'Unknown artist' : tr.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PlaylistShelf extends ConsumerWidget {
  const _PlaylistShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final lists = ref.watch(playlistsProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          'Your playlists',
          action: TextButton.icon(
            onPressed: () => createPlaylistFlow(context, ref),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New'),
          ),
        ),
        if (lists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'No playlists yet. Tap New, or long-press any song → Add to playlist.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          )
        else
          for (final p in lists.take(6))
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: Icon(Icons.queue_music_rounded, color: t.accent),
              title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(plural(p.trackCount, 'song')),
              onTap: () => context.push(playlistRoute(p.id)),
            ),
      ],
    );
  }
}

class _RewindCard extends StatelessWidget {
  const _RewindCard();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      // Matte: the accent mixed into the card colour, not a glossy fill.
      child: Material(
        borderRadius: BorderRadius.circular(t.radiusLg),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(t.surfaceRaised, t.accent, 0.34)!,
                Color.lerp(t.surfaceRaised, t.accent, 0.20)!,
              ],
            ),
          ),
          child: InkWell(
            onTap: () => context.push('/rewind'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.fast_rewind_rounded, color: t.accent, size: 28),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your Rewind',
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: t.ink,
                          ),
                        ),
                        Text(
                          'Top songs, artists and your listening clock',
                          style: text.bodyMedium?.copyWith(color: t.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: t.inkMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
