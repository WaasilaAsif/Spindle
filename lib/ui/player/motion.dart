import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';

/// Play ⇄ pause icon that pops (scale + fade) instead of snapping.
class PlayPauseIcon extends StatelessWidget {
  const PlayPauseIcon({super.key, required this.playing, this.size});
  final bool playing;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AnimatedSwitcher(
      duration: t.motionFast,
      switchInCurve: t.curve,
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: Tween(begin: 0.6, end: 1.0).animate(anim),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: Icon(
        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        // The key tells AnimatedSwitcher the icon changed (same widget type).
        key: ValueKey(playing),
        size: size,
        semanticLabel: playing ? 'Pause' : 'Play',
      ),
    );
  }
}

/// Cross-fades [child] with a small upward slide whenever [songId] changes —
/// for titles and covers when the next song starts.
class SongSwitcher extends StatelessWidget {
  const SongSwitcher({
    super.key,
    required this.songId,
    required this.child,
    this.alignment = Alignment.centerLeft,
  });
  final String songId;
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AnimatedSwitcher(
      duration: t.motionMedium,
      switchInCurve: t.curve,
      switchOutCurve: Curves.easeIn,
      // Old and new stacked in place, so the layout doesn't jump.
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.08),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(songId), child: child),
    );
  }
}

/// Shrinks its child slightly while a finger is on it — tactile feedback
/// for big buttons.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});
  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    // Listener sees the pointer without competing with the button's own tap.
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.9 : 1,
        duration: context.tokens.motionFast,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
