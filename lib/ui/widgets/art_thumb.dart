import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../platform/library_api.g.dart';
import '../../theme/tokens.dart';

/// Memoises artwork lookups (album id + size → file path or null) so a list
/// that scrolls back and forth never asks the platform twice.
class _ArtCache {
  static const _max = 800;
  final _map = <String, Future<String?>>{}; // insertion-ordered (LRU)

  Future<String?> get(ArtworkHostApi api, String uri, String albumId, int px) {
    final key = '$albumId@$px';
    final hit = _map.remove(key);
    if (hit != null) return _map[key] = hit; // move to most-recent
    final f = api.artworkFor(uri, albumId, px).catchError((_) => null);
    _map[key] = f;
    if (_map.length > _max) _map.remove(_map.keys.first);
    return f;
  }
}

final _cache = _ArtCache();

/// Downscaled album art with a typographic placeholder.
///
/// Thumbnails are bucketed to two sizes (list rows vs. grid/detail) so the
/// disk cache stays small and hit rates stay high.
class ArtThumb extends ConsumerStatefulWidget {
  const ArtThumb({
    super.key,
    required this.trackUri,
    required this.albumSourceId,
    required this.size,
    required this.label,
    this.radius,
    this.overridePath,
  });

  final String trackUri;
  final String albumSourceId;
  final double size;
  final String label;
  final double? radius;

  /// User-chosen cover (Edit info → Cover); wins over embedded art.
  final String? overridePath;

  @override
  ConsumerState<ArtThumb> createState() => _ArtThumbState();
}

class _ArtThumbState extends ConsumerState<ArtThumb> {
  Future<String?>? _future;
  int _px = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(ArtThumb old) {
    super.didUpdateWidget(old);
    if (old.albumSourceId != widget.albumSourceId ||
        old.size != widget.size ||
        old.overridePath != widget.overridePath) {
      _resolve();
    }
  }

  void _resolve() {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final want = widget.size * dpr;
    _px = want <= 160 ? 160 : 600;
    if (widget.overridePath != null) {
      _future = Future.value(widget.overridePath);
      return;
    }
    _future = _cache.get(
      ref.read(artworkApiProvider),
      widget.trackUri,
      widget.albumSourceId,
      _px,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final radius = BorderRadius.circular(widget.radius ?? t.artRadius);
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox.square(
        dimension: widget.size,
        child: FutureBuilder<String?>(
          future: _future,
          builder: (context, snap) {
            final path = snap.data;
            final placeholder = _Placeholder(
              label: widget.label,
              size: widget.size,
            );
            if (path == null) return placeholder;
            return Image.file(
              File(path),
              fit: BoxFit.cover,
              cacheWidth: _px,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => placeholder,
              frameBuilder: (context, child, frame, sync) {
                if (sync) return child; // already decoded: no fade
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: t.motionMedium,
                  curve: t.curve,
                  child: child,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.label, required this.size});
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final letter = label.trim().isEmpty
        ? '♪'
        : label.trim().characters.first.toUpperCase();
    // Stable hue per album name so placeholders vary but don't flicker.
    final hue = (label.hashCode % 360).toDouble().abs();
    final bg = HSLColor.fromAHSL(
      1,
      hue,
      0.25,
      t.brightness == Brightness.dark ? 0.22 : 0.84,
    ).toColor();
    return ColoredBox(
      color: bg,
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            color: t.ink.withValues(alpha: 0.55),
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// Which cover to take colours from; a record, so equal keys share a result.
typedef ArtColorKey = ({
  String uri,
  String albumSourceId,
  String? override,
  Brightness brightness,
});

/// Colours picked from a cover (Material's own quantizer, no extra package),
/// for the player background and buttons. Null when there is no art.
final artColorsProvider = FutureProvider.autoDispose
    .family<ColorScheme?, ArtColorKey>((ref, k) async {
      final path = (k.override?.isNotEmpty ?? false)
          ? k.override
          : await _cache.get(
              ref.read(artworkApiProvider),
              k.uri,
              k.albumSourceId,
              160,
            );
      if (path == null || path.isEmpty) return null;
      try {
        return await ColorScheme.fromImageProvider(
          // Small copy: quantizing is quick and stays off the frame budget.
          provider: ResizeImage(FileImage(File(path)), width: 96),
          brightness: k.brightness,
        );
      } catch (_) {
        return null; // unreadable image: fall back to the theme accent
      }
    });
