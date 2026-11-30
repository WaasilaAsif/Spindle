import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../player/player_providers.dart';
import '../../theme/tokens.dart';
import '../widgets/art_thumb.dart';

const kMiniPlayerHeight = 64.0;

/// Wraps every screen: content on top, mini player pinned above the system
/// navigation bar whenever something is loaded (hidden on Now Playing).
class PlayerShell extends ConsumerWidget {
  const PlayerShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(mediaItemProvider).value;
    return ListenableBuilder(
      listenable: appRouter.routerDelegate,
      builder: (context, _) {
        final path = appRouter.routerDelegate.currentConfiguration.uri.path;
        final onPlayer = path == '/player';
        final show = item != null && !onPlayer && !tabPaths.contains(path);
        if (!show) return child;
        return Column(
          children: [
            // Content no longer needs to clear the nav bar: the mini player does.
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: child,
              ),
            ),
            // The shell sits above the Navigator, so give the mini player its
            // own Overlay — tooltips/ink need one ("No Overlay widget found").
            // The entry reads the current song from providers, so it never
            // needs rebuilding.
            SizedBox(
              height:
                  kMiniPlayerHeight + MediaQuery.viewPaddingOf(context).bottom,
              child: Overlay(
                initialEntries: [
                  OverlayEntry(
                    builder: (_) => const MiniPlayer(padForNavBar: true),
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

/// Compact now-playing bar. [padForNavBar] when it's the bottom-most element
/// (detail screens); inside the tab scaffold the NavigationBar does that.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key, this.padForNavBar = false});
  final bool padForNavBar;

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
        child: Padding(
          padding: EdgeInsets.only(
            bottom: padForNavBar ? MediaQuery.viewPaddingOf(context).bottom : 0,
          ),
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
