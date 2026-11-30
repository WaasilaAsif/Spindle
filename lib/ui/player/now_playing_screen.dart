import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../player/player_providers.dart';
import '../../player/spindle_audio_handler.dart';
import '../../theme/tokens.dart';
import '../common/format.dart';
import '../widgets/art_thumb.dart';
import 'queue_sheet.dart';

/// Functional player screen. M3 restyles it per theme (PlayerLayout token).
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

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Queue',
            icon: const Icon(Icons.queue_music_rounded),
            onPressed: () => showQueueSheet(context),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final art = (box.maxWidth - 56).clamp(160.0, box.maxHeight * 0.5);
            return Padding(
              padding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
              child: Column(
                children: [
                  const Spacer(),
                  Hero(
                    tag: 'now-playing-art',
                    child: ArtThumb(
                      trackUri: item.extras!['uri'] as String,
                      albumSourceId: item.extras!['albumSourceId'] as String,
                      size: art,
                      label: item.album ?? item.title,
                      radius: t.radiusMd,
                    ),
                  ),
                  const Spacer(),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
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
                  const SizedBox(height: 16),
                  _SeekBar(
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
                        color: shuffle ? t.accent : t.inkMuted,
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
                      SizedBox.square(
                        dimension: 72,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: playing ? handler.pause : handler.play,
                          child: Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 40,
                            semanticLabel: playing ? 'Pause' : 'Play',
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
                            : t.accent,
                        icon: Icon(
                          repeat == AudioServiceRepeatMode.one
                              ? Icons.repeat_one_rounded
                              : Icons.repeat_rounded,
                        ),
                        // off → all → one → off
                        onPressed: () => handler.setRepeatMode(switch (repeat) {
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
    );
  }
}

/// Slider that follows playback but doesn't fight the finger while dragging.
class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.handler, required this.total});
  final SpindleAudioHandler handler;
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
                trackHeight: 3,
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
