import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/extraction/naming.dart';
import '../../extraction/extraction_controller.dart';
import '../../player/player_providers.dart';
import '../../theme/tokens.dart';
import '../common/insets.dart';

/// Pick a video, pull its audio into Music/Spindle, then play it.
class ExtractScreen extends ConsumerWidget {
  const ExtractScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(extractionProvider);
    final c = ref.read(extractionProvider.notifier);
    final t = context.tokens;
    final text = Theme.of(context).textTheme;

    Widget body = switch (s) {
      ExtractionIdle() => _Intro(onPick: c.pickAndExtract),
      ExtractionRunning(:final videoName, :final progress) => _Status(
        icon: Icons.graphic_eq_rounded,
        title: 'Extracting audio…',
        subtitle: videoName,
        child: Column(
          children: [
            _ProgressBar(progress: progress),
            const SizedBox(height: 24),
            OutlinedButton(onPressed: c.cancel, child: const Text('Cancel')),
          ],
        ),
      ),
      ExtractionDone(:final result) => _Status(
        icon: Icons.check_circle_rounded,
        title: 'Saved',
        subtitle: '${result.folder}/${result.fileName}',
        child: Column(
          children: [
            Text(
              result.copied
                  ? 'Copied the original ${codecLabel(result.codec)} audio. '
                        'No quality lost.'
                  : 'Converted from ${codecLabel(result.codec)} to AAC '
                        '256 kbps, because this format can’t be copied '
                        'as is.',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: t.inkMuted),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => _play(context, ref, result.uri),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Play now'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                c.reset();
                c.pickAndExtract();
              },
              child: const Text('Extract another'),
            ),
          ],
        ),
      ),
      ExtractionFailed(:final videoName, :final message) => _Status(
        icon: Icons.error_outline_rounded,
        title: 'Couldn’t extract',
        subtitle: videoName,
        child: Column(
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: t.inkMuted),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                c.reset();
                c.pickAndExtract();
              },
              child: const Text('Choose another video'),
            ),
          ],
        ),
      ),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Extract audio')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(24, 16, 24, bottomInset(context) + 24),
        children: [
          AnimatedSwitcher(
            duration: t.motionMedium,
            child: KeyedSubtree(key: ValueKey(s.runtimeType), child: body),
          ),
        ],
      ),
    );
  }

  Future<void> _play(BuildContext context, WidgetRef ref, String uri) async {
    final songs = await ref.read(songsProvider.future);
    final i = songs.indexWhere((t) => t.uri == uri);
    if (i < 0) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Still adding it to your library. Try again in a moment. '
            '(Clips shorter than your minimum length stay hidden.)',
          ),
        ),
      );
      return;
    }
    await ref.read(playerControllerProvider).playTracks([songs[i]], 0);
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.onPick});
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    Widget point(IconData icon, String s) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: t.accent),
          const SizedBox(width: 12),
          Expanded(child: Text(s, style: text.bodyMedium)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Center(
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: Color.lerp(t.surfaceRaised, t.accent, 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.movie_filter_outlined, size: 44, color: t.accent),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Turn a video into a song',
          textAlign: TextAlign.center,
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        point(
          Icons.high_quality_outlined,
          'The audio is copied as is when possible, so nothing is lost.',
        ),
        point(
          Icons.folder_outlined,
          'Saved to Music/Spindle and added to your library.',
        ),
        point(Icons.video_file_outlined, 'Your video stays untouched.'),
        point(
          Icons.lock_outline_rounded,
          'Works offline. Only local videos, never links.',
        ),
        const SizedBox(height: 28),
        FilledButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.video_library_outlined),
          label: const Text('Choose a video'),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });
  final IconData icon;
  final String title, subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const SizedBox(height: 32),
        Icon(icon, size: 56, color: t.accent),
        const SizedBox(height: 16),
        Text(
          title,
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: text.bodyMedium?.copyWith(color: t.inkMuted),
        ),
        const SizedBox(height: 24),
        child,
      ],
    );
  }
}

/// Rose fill on a dark track that glides to each new value, with a light
/// sheen sweeping across so it looks alive between updates, and a
/// percentage that counts up with it.
class _ProgressBar extends StatefulWidget {
  const _ProgressBar({required this.progress});
  final double progress;

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar>
    with SingleTickerProviderStateMixin {
  late final _sheen = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final started = widget.progress > 0;
    // Animates from the previous value to the new one.
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.progress),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, p, _) => Column(
        children: [
          SizedBox(
            height: 12,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LayoutBuilder(
                builder: (context, box) {
                  // Before the first update, a short segment slides back
                  // and forth instead.
                  final w = started ? box.maxWidth * p : box.maxWidth * 0.3;
                  return AnimatedBuilder(
                    animation: _sheen,
                    builder: (context, _) {
                      final left = started
                          ? 0.0
                          : (box.maxWidth - w) *
                                (0.5 -
                                    0.5 * math.cos(_sheen.value * 2 * math.pi));
                      return Stack(
                        children: [
                          Container(color: t.surfaceRaised),
                          Positioned(
                            left: left,
                            width: w,
                            top: 0,
                            bottom: 0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                gradient: LinearGradient(
                                  colors: [
                                    t.accent,
                                    Color.lerp(t.accent, Colors.white, 0.45)!,
                                    t.accent,
                                  ],
                                  stops: [
                                    (_sheen.value - 0.25).clamp(0.0, 1.0),
                                    _sheen.value,
                                    (_sheen.value + 0.25).clamp(0.0, 1.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            started ? '${(p * 100).round()} %' : 'Starting…',
            style: text.titleMedium?.copyWith(
              color: t.ink,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
