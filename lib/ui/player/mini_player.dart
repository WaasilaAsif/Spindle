import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../player/player_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/art_thumb.dart';
import 'motion.dart';

const kMiniPlayerHeight = 64.0;

/// Wraps every screen: content on top, then the mini player and the tab bar,
/// pinned to the bottom. They sit outside the Navigator, so they stay still
/// while pages slide in and out (hidden on Now Playing and while typing).
class PlayerShell extends ConsumerWidget {
  const PlayerShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasItem = ref.watch(mediaItemProvider).value != null;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return ListenableBuilder(
      listenable: appRouter.routerDelegate,
      builder: (context, _) {
        // `uri` is the base location; pushed pages (album, player…) are
        // only visible in the last match.
        final config = appRouter.routerDelegate.currentConfiguration;
        // Empty until the first route loads (`.last` would throw).
        final path = config.isEmpty ? '' : config.last.matchedLocation;
        // Keep the same tree shape when hidden so pages keep their state.
        final hide = path == '/player' || typing;
        final tab = tabIndexFor(path);
        final onTabPage = tabOrder.contains(path);
        return Column(
          children: [
            // The bars below clear the system nav bar, so content needn't.
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: !hide,
                child: child,
              ),
            ),
            // Bars size themselves (no fixed height), so large fonts or a
            // 3-button system nav bar can't make them overflow.
            if (!hide)
              // One coloured block, so no window black shows between or
              // around the bars. removeTop: the tab bar's SafeArea would
              // otherwise add the status-bar height above it (the big gap).
              ColoredBox(
                color: context.tokens.surface,
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasItem) const MiniPlayer(),
                      _TabBar(tab: tab, onTabPage: onTabPage),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.tab, required this.onTabPage});
  final int tab;
  final bool onTabPage;

  @override
  Widget build(BuildContext context) {
    // Cap font scaling here so large system fonts can't overflow the bar.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => goTab(i, onTabPage: onTabPage),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
            tooltip: '', // tooltips need an Overlay; label is visible
          ),
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            selectedIcon: Icon(Icons.library_music_rounded),
            label: 'Library',
            tooltip: '', // tooltips need an Overlay; label is visible
          ),
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            label: 'Search',
            tooltip: '', // tooltips need an Overlay; label is visible
          ),
          NavigationDestination(
            icon: Icon(Icons.queue_music_outlined),
            selectedIcon: Icon(Icons.queue_music_rounded),
            label: 'Playlists',
            tooltip: '', // tooltips need an Overlay; label is visible
          ),
        ],
      ),
    );
  }
}

/// Compact now-playing bar, shown above the tab bar. Swipe it sideways to
/// stop playback and clear the queue.
class MiniPlayer extends ConsumerStatefulWidget {
  const MiniPlayer({super.key});

  @override
  ConsumerState<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends ConsumerState<MiniPlayer> {
  /// Song swiped away. Hidden at once: Dismissible must leave the tree
  /// right after the swipe, before the player has finished stopping.
  String? _dismissed;

  @override
  Widget build(BuildContext context) {
    final item = ref.watch(mediaItemProvider).value;
    if (item == null) {
      _dismissed = null;
      return const SizedBox.shrink();
    }
    if (item.id == _dismissed) return const SizedBox.shrink();
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final handler = ref.watch(audioHandlerProvider).value;
    final playing = ref.watch(playbackStateProvider).value?.playing ?? false;
    final total = item.duration?.inMilliseconds ?? 0;
    final uri = item.extras!['uri'] as String;
    final albumId = item.extras!['albumSourceId'] as String;
    final override = item.extras!['art'] as String?;
    final cover = t.useArtAccent
        ? ref
              .watch(
                artColorsProvider((
                  uri: uri,
                  albumSourceId: albumId,
                  override: override,
                  brightness: t.brightness,
                )),
              )
              .value
        : null;
    final tint = cover?.primary ?? t.accent;

    // Full-width card sitting on the tab bar, rounded on top.
    return Dismissible(
      key: ValueKey('mini-${item.id}'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) {
        setState(() => _dismissed = item.id);
        handler?.dismiss();
      },
      child: Material(
        color: Color.lerp(t.surfaceRaised, tint, 0.10),
        borderRadius: BorderRadius.vertical(top: Radius.circular(t.radiusMd)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => appRouter.push('/player'),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15, // two text lines must fit in 64 px
            child: SizedBox(
              height: kMiniPlayerHeight,
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const SizedBox(width: 12),
                        Hero(
                          tag: 'now-playing-art',
                          child: SongSwitcher(
                            songId: item.id,
                            alignment: Alignment.center,
                            child: ArtThumb(
                              trackUri: uri,
                              albumSourceId: albumId,
                              overridePath: override,
                              size: 44,
                              label: item.album ?? item.title,
                              radius: t.radiusSm,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SongSwitcher(
                            songId: item.id,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleMedium?.copyWith(
                                    fontSize: 14.5,
                                  ),
                                ),
                                Text(
                                  item.artist ?? 'Unknown artist',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodyMedium?.copyWith(
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          iconSize: 30,
                          onPressed: () =>
                              playing ? handler?.pause() : handler?.play(),
                          icon: PlayPauseIcon(playing: playing),
                        ),
                        IconButton(
                          onPressed: handler?.skipToNext,
                          icon: const Icon(
                            Icons.skip_next_rounded,
                            semanticLabel: 'Next',
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                  // Thin progress line; only this rebuilds on position ticks.
                  StreamBuilder<Duration>(
                    stream: handler?.positionStream,
                    builder: (context, snap) {
                      final pos = snap.data?.inMilliseconds ?? 0;
                      return LinearProgressIndicator(
                        value: total == 0 ? 0 : (pos / total).clamp(0, 1),
                        minHeight: 2,
                        backgroundColor: t.divider,
                        color: tint,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
