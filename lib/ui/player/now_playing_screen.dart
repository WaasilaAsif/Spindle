import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/collection_providers.dart';
import '../../app/providers.dart';
import '../../data/db/collections.dart';
import '../../player/player_providers.dart';
import '../../player/spindle_audio_handler.dart';
import '../../theme/tokens.dart';
import '../common/format.dart';
import '../common/insets.dart';
import '../widgets/art_thumb.dart';
import 'motion.dart';
import 'queue_sheet.dart';

/// Player screen. With [SpindleTokens.useArtAccent] the background, seek bar
/// and play button take their colour from the cover, so each album looks
/// different; otherwise the theme accent is used.
class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final item = ref.watch(mediaItemProvider).value;
    final handler = ref.watch(audioHandlerProvider).value;
    final state = ref.watch(playbackStateProvider).value;

    if (item == null || handler == null) {
      return const Scaffold(body: Center(child: Text('Nothing playing')));
    }
    final playing = state?.playing ?? false;
    final shuffle = state?.shuffleMode == AudioServiceShuffleMode.all;
    final repeat = state?.repeatMode ?? AudioServiceRepeatMode.none;
    final artUri = item.extras!['uri'] as String;
    final artAlbum = item.extras!['albumSourceId'] as String;
    final artOverride = item.extras!['art'] as String?;
    final cover = t.useArtAccent
        ? ref
              .watch(
                artColorsProvider((
                  uri: artUri,
                  albumSourceId: artAlbum,
                  override: artOverride,
                  brightness: t.brightness,
                )),
              )
              .value
        : null;
    final tint = cover?.primary ?? t.accent;
    final onTint = cover?.onPrimary ?? t.onAccent;
    final dark = t.brightness == Brightness.dark;

    // AnimatedContainer blends the gradient when the song (and cover) changes.
    return AnimatedContainer(
      duration: t.motionSlow,
      curve: t.curve,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.75],
          colors: [
            Color.lerp(t.background, tint, dark ? 0.42 : 0.22)!,
            t.background,
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          title: (item.album ?? '').isEmpty
              ? null
              : Text(
                  item.album!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelLarge?.copyWith(color: t.inkMuted),
                ),
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
            onPressed: () => context.pop(),
          ),
          actions: [
            _FavoriteButton(trackId: item.id),
            _SleepButton(handler: handler),
            IconButton(
              tooltip: 'Queue',
              icon: const Icon(Icons.queue_music_rounded),
              onPressed: () => showQueueSheet(context),
            ),
          ],
        ),
        // Fling down anywhere (outside the seek bar) to close, like a sheet.
        body: GestureDetector(
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) > 700) context.pop();
          },
          child: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, box) {
                // Leave room for title (2 lines), artist, seek bar and controls
                // at the user's font size; the cover takes what is left.
                final reserved =
                    textLinesHeight(context, [
                      text.headlineSmall,
                      text.headlineSmall,
                      text.titleMedium,
                      text.labelSmall,
                    ]) +
                    32 + // padding
                    28 + // gaps
                    48 + // slider
                    72 + // controls
                    24; // breathing room
                final art = (box.maxWidth - 56)
                    .clamp(0.0, box.maxHeight - reserved)
                    .clamp(96.0, double.infinity);
                return Padding(
                  padding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
                  child: Column(
                    children: [
                      const Spacer(),
                      Hero(
                        tag: 'now-playing-art',
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(t.radiusLg),
                            boxShadow: [
                              BoxShadow(
                                color: Color.lerp(
                                  Colors.black,
                                  tint,
                                  0.35,
                                )!.withValues(alpha: dark ? 0.55 : 0.3),
                                blurRadius: 40,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          child: SongSwitcher(
                            songId: item.id,
                            alignment: Alignment.center,
                            child: ArtThumb(
                              trackUri: artUri,
                              albumSourceId: artAlbum,
                              overridePath: artOverride,
                              size: art,
                              label: item.album ?? item.title,
                              radius: t.radiusLg,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        // Full width, so the title stays left-aligned.
                        width: double.infinity,
                        child: SongSwitcher(
                          songId: item.id,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.artist ?? 'Unknown artist',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleMedium?.copyWith(
                                  color: t.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _SeekBar(
                        color: tint,
                        handler: handler,
                        total: item.duration ?? Duration.zero,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            tooltip: shuffle ? 'Shuffle on' : 'Shuffle off',
                            isSelected: shuffle,
                            color: shuffle ? tint : t.inkMuted,
                            icon: const Icon(Icons.shuffle_rounded),
                            onPressed: () => handler.setShuffleMode(
                              shuffle
                                  ? AudioServiceShuffleMode.none
                                  : AudioServiceShuffleMode.all,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Previous',
                            iconSize: 36,
                            icon: const Icon(Icons.skip_previous_rounded),
                            onPressed: handler.skipToPrevious,
                          ),
                          PressScale(
                            child: SizedBox.square(
                              dimension: 72,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: tint,
                                  foregroundColor: onTint,
                                  shape: const CircleBorder(),
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: playing
                                    ? handler.pause
                                    : handler.play,
                                child: PlayPauseIcon(
                                  playing: playing,
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Next',
                            iconSize: 36,
                            icon: const Icon(Icons.skip_next_rounded),
                            onPressed: handler.skipToNext,
                          ),
                          IconButton(
                            tooltip: switch (repeat) {
                              AudioServiceRepeatMode.one => 'Repeat one',
                              AudioServiceRepeatMode.none => 'Repeat off',
                              _ => 'Repeat all',
                            },
                            color: repeat == AudioServiceRepeatMode.none
                                ? t.inkMuted
                                : tint,
                            icon: Icon(
                              repeat == AudioServiceRepeatMode.one
                                  ? Icons.repeat_one_rounded
                                  : Icons.repeat_rounded,
                            ),
                            // off → all → one → off
                            onPressed: () =>
                                handler.setRepeatMode(switch (repeat) {
                                  AudioServiceRepeatMode.none =>
                                    AudioServiceRepeatMode.all,
                                  AudioServiceRepeatMode.one =>
                                    AudioServiceRepeatMode.none,
                                  _ => AudioServiceRepeatMode.one,
                                }),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Slider that follows playback but doesn't fight the finger while dragging.
class _SeekBar extends StatefulWidget {
  const _SeekBar({
    required this.handler,
    required this.total,
    required this.color,
  });
  final SpindleAudioHandler handler;
  final Color color;
  final Duration total;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final totalMs = widget.total.inMilliseconds.toDouble();
    return StreamBuilder<Duration>(
      stream: widget.handler.positionStream,
      initialData: widget.handler.position,
      builder: (context, snap) {
        final pos = (_drag ?? snap.data!.inMilliseconds.toDouble()).clamp(
          0.0,
          totalMs <= 0 ? 0.0 : totalMs,
        );
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: widget.color,
                thumbColor: widget.color,
                inactiveTrackColor: context.tokens.ink.withValues(alpha: 0.16),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: SliderComponentShape.noOverlay,
              ),
              child: Slider(
                value: pos,
                max: totalMs <= 0 ? 1 : totalMs,
                onChanged: (v) => setState(() => _drag = v),
                onChangeEnd: (v) {
                  widget.handler.seek(Duration(milliseconds: v.round()));
                  setState(() => _drag = null);
                },
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDuration(pos.round()), style: text.labelSmall),
                Text(formatDuration(totalMs.round()), style: text.labelSmall),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _FavoriteButton extends ConsumerWidget {
  const _FavoriteButton({required this.trackId});
  final String trackId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fav = ref.watch(isFavoriteProvider(trackId)).value ?? false;
    return IconButton(
      tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
      color: fav ? context.tokens.accent : null,
      icon: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded),
      onPressed: () => ref.read(databaseProvider).toggleFavorite(trackId),
    );
  }
}

/// Moon icon; lit when a timer is running. Tap to choose a duration.
class _SleepButton extends StatelessWidget {
  const _SleepButton({required this.handler});
  final SpindleAudioHandler handler;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SleepTimer?>(
      valueListenable: handler.sleepTimer,
      builder: (context, timer, _) => IconButton(
        tooltip: timer == null ? 'Sleep timer' : 'Sleep timer on',
        color: timer == null ? null : context.tokens.accent,
        icon: Icon(
          timer == null ? Icons.bedtime_outlined : Icons.bedtime_rounded,
        ),
        onPressed: () => _choose(context, timer),
      ),
    );
  }

  void _choose(BuildContext context, SleepTimer? current) {
    String remaining() {
      final at = current?.at;
      if (current?.endOfTrack == true) return 'Stops after this song';
      if (at == null) return '';
      final mins = at.difference(DateTime.now()).inMinutes + 1;
      return 'Stops in about $mins min';
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Sleep timer'),
              subtitle: current == null ? null : Text(remaining()),
            ),
            for (final m in const [15, 30, 45, 60])
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('$m minutes'),
                onTap: () {
                  Navigator.pop(sheet);
                  handler.setSleepTimer(after: Duration(minutes: m));
                },
              ),
            ListTile(
              leading: const Icon(Icons.music_off_outlined),
              title: const Text('End of this song'),
              onTap: () {
                Navigator.pop(sheet);
                handler.setSleepTimer(endOfTrack: true);
              },
            ),
            if (current != null)
              ListTile(
                leading: const Icon(Icons.close_rounded),
                title: const Text('Turn off timer'),
                onTap: () {
                  Navigator.pop(sheet);
                  handler.cancelSleepTimer();
                },
              ),
          ],
        ),
      ),
    );
  }
}
