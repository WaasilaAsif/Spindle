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
    final streaming = t.playerLayout == PlayerLayout.streaming;

    Widget artwork(double size, double radius) => SongSwitcher(
      songId: item.id,
      alignment: Alignment.center,
      child: ArtThumb(
        trackUri: artUri,
        albumSourceId: artAlbum,
        overridePath: artOverride,
        size: size,
        label: item.album ?? item.title,
        radius: radius,
      ),
    );

    final titleStyle = (streaming ? text.headlineMedium : text.headlineSmall)
        ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5);
    final info = SizedBox(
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
              style: titleStyle,
            ),
            const SizedBox(height: 4),
            Text(
              item.artist ?? 'Unknown artist',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium?.copyWith(color: t.inkMuted),
            ),
          ],
        ),
      ),
    );
    final seek = _SeekBar(
      color: tint,
      handler: handler,
      total: item.duration ?? Duration.zero,
    );
    final controls = Row(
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
              onPressed: playing ? handler.pause : handler.play,
              child: PlayPauseIcon(playing: playing, size: 40),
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
          color: repeat == AudioServiceRepeatMode.none ? t.inkMuted : tint,
          icon: Icon(
            repeat == AudioServiceRepeatMode.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
          ),
          // off → all → one → off
          onPressed: () => handler.setRepeatMode(switch (repeat) {
            AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
            AudioServiceRepeatMode.one => AudioServiceRepeatMode.none,
            _ => AudioServiceRepeatMode.one,
          }),
        ),
      ],
    );

    // Room for title (2 lines), artist, seek bar and controls at the user's
    // font size; the cover takes what is left.
    final reserved =
        textLinesHeight(context, [
          titleStyle,
          titleStyle,
          text.titleMedium,
          text.labelSmall,
        ]) +
        32 + // padding
        28 + // gaps
        48 + // slider
        72 + // controls
        24; // breathing room

    // Night Stream's background is one flat tint the cover fades into;
    // Minimal uses a gradient from the cover colour.
    final streamBg = Color.lerp(t.background, tint, 0.12)!;

    // AnimatedContainer blends the colours when the song (and cover) changes.
    return AnimatedContainer(
      duration: t.motionSlow,
      curve: t.curve,
      decoration: BoxDecoration(
        color: streaming ? streamBg : null,
        gradient: streaming
            ? null
            : LinearGradient(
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
        // Night Stream: the cover runs up under the status bar.
        extendBodyBehindAppBar: streaming,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          foregroundColor: streaming ? Colors.white : null,
          centerTitle: true,
          title: (item.album ?? '').isEmpty
              ? null
              : Text(
                  item.album!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelLarge?.copyWith(
                    color: streaming ? Colors.white70 : t.inkMuted,
                  ),
                ),
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
            onPressed: () => context.pop(),
          ),
          actions: [
            if (!streaming) _FavoriteButton(trackId: item.id),
            IconButton(
              tooltip: 'Sound',
              icon: const Icon(Icons.graphic_eq_rounded),
              onPressed: () => context.push('/equalizer'),
            ),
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
          child: LayoutBuilder(
            builder: (context, box) => streaming
                ? _streamingBody(
                    context,
                    box,
                    reserved: reserved,
                    background: streamBg,
                    artwork: artwork,
                    info: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: info),
                        _FavoriteButton(trackId: item.id),
                      ],
                    ),
                    seek: seek,
                    controls: controls,
                  )
                : SafeArea(
                    top: false,
                    child: Padding(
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
                              child: artwork(
                                (box.maxWidth - 56)
                                    .clamp(0.0, box.maxHeight - reserved)
                                    .clamp(96.0, double.infinity),
                                t.radiusLg,
                              ),
                            ),
                          ),
                          const Spacer(),
                          info,
                          const SizedBox(height: 16),
                          seek,
                          const SizedBox(height: 8),
                          controls,
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// Night Stream: edge-to-edge cover that fades into the background, with
  /// big type underneath.
  Widget _streamingBody(
    BuildContext context,
    BoxConstraints box, {
    required double reserved,
    required Color background,
    required Widget Function(double size, double radius) artwork,
    required Widget info,
    required Widget seek,
    required Widget controls,
  }) {
    final w = box.maxWidth;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final coverH = (box.maxHeight - reserved - bottom).clamp(120.0, w);
    return Column(
      children: [
        SizedBox(
          width: w,
          height: coverH,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'now-playing-art',
                // A square cover cropped to the space left (centre kept).
                child: ClipRect(
                  child: OverflowBox(
                    maxWidth: w,
                    maxHeight: w,
                    child: artwork(w, 0),
                  ),
                ),
              ),
              // Darkens the top so the app bar icons stay readable.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [Color(0x73000000), Color(0x00000000)],
                  ),
                ),
              ),
              // Melts the bottom of the cover into the page.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.55, 1],
                    colors: [background.withValues(alpha: 0), background],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 16 + bottom),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [info, seek, controls],
            ),
          ),
        ),
      ],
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
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
          ),
          child: SingleChildScrollView(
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
        ),
      ),
    );
  }
}
