import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../player/player_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/art_thumb.dart';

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
    final navHeight = Theme.of(context).navigationBarTheme.height ?? 80;
    return ListenableBuilder(
      listenable: appRouter.routerDelegate,
      builder: (context, _) {
        final path = appRouter.routerDelegate.currentConfiguration.uri.path;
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
            if (!hide)
              // The shell sits above the Navigator, so give the bars their
              // own Overlay: tooltips/ink need one ("No Overlay widget found").
              SizedBox(
                height:
                    (hasItem ? kMiniPlayerHeight : 0) +
                    navHeight +
                    MediaQuery.viewPaddingOf(context).bottom,
                child: Overlay(
                  // Key on the inputs so the entry is rebuilt when they change.
                  key: ValueKey((tab, onTabPage, hasItem)),
                  initialEntries: [
                    OverlayEntry(
                      builder: (_) => Column(
                        children: [
                          if (hasItem) const MiniPlayer(),
                          _TabBar(tab: tab, onTabPage: onTabPage),
                        ],
                      ),
                    ),
                  ],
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
          ),
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            selectedIcon: Icon(Icons.library_music_rounded),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Icon(Icons.queue_music_outlined),
            selectedIcon: Icon(Icons.queue_music_rounded),
            label: 'Playlists',
          ),
        ],
      ),
    );
  }
}

/// Compact now-playing bar, shown above the tab bar.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(mediaItemProvider).value;
    if (item == null) return const SizedBox.shrink();
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final handler = ref.watch(audioHandlerProvider).value;
    final playing = ref.watch(playbackStateProvider).value?.playing ?? false;
    final total = item.duration?.inMilliseconds ?? 0;

    return Material(
      color: t.surfaceRaised,
      child: InkWell(
        onTap: () => appRouter.push('/player'),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15, // two text lines must fit in 64 px
          child: SizedBox(
            height: kMiniPlayerHeight,
            child: Column(
              children: [
                // Thin progress line; only this rebuilds on position ticks.
                StreamBuilder<Duration>(
                  stream: handler?.positionStream,
                  builder: (context, snap) {
                    final pos = snap.data?.inMilliseconds ?? 0;
                    return LinearProgressIndicator(
                      value: total == 0 ? 0 : (pos / total).clamp(0, 1),
                      minHeight: 2,
                      backgroundColor: t.divider,
                      color: t.accent,
                    );
                  },
                ),
                Expanded(
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Hero(
                        tag: 'now-playing-art',
                        child: ArtThumb(
                          trackUri: item.extras!['uri'] as String,
                          albumSourceId:
                              item.extras!['albumSourceId'] as String,
                          overridePath: item.extras!['art'] as String?,
                          size: 44,
                          label: item.album ?? item.title,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleMedium?.copyWith(fontSize: 14.5),
                            ),
                            Text(
                              item.artist ?? 'Unknown artist',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: playing ? 'Pause' : 'Play',
                        iconSize: 30,
                        onPressed: () =>
                            playing ? handler?.pause() : handler?.play(),
                        icon: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next',
                        onPressed: handler?.skipToNext,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                      const SizedBox(width: 4),
                    ],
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
