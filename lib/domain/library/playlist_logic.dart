// Pure helpers for playlists and play counting (unit-tested).

/// Returns [items] with the element at [from] moved to [to] (both are
/// indices in the original list; [to] is where it should end up).
List<T> moveItem<T>(List<T> items, int from, int to) {
  if (from == to || from < 0 || from >= items.length) return List.of(items);
  final out = List.of(items);
  final x = out.removeAt(from);
  out.insert(to.clamp(0, out.length), x);
  return out;
}

/// A track "counts" as played once you've heard 30 s of it, or half of it if
/// it's shorter than a minute — so skipping through doesn't inflate stats.
bool countsAsPlay(Duration listened, Duration length) {
  if (length <= Duration.zero) return listened >= const Duration(seconds: 30);
  final half = length ~/ 2;
  final threshold = half < const Duration(seconds: 30)
      ? half
      : const Duration(seconds: 30);
  return listened >= threshold;
}

/// Trimmed, de-duplicated playlist name; empty input gets a default.
String cleanPlaylistName(String raw, Iterable<String> existing) {
  var base = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (base.isEmpty) base = 'New playlist';
  final taken = existing.map((e) => e.toLowerCase()).toSet();
  if (!taken.contains(base.toLowerCase())) return base;
  for (var i = 2; ; i++) {
    final candidate = '$base $i';
    if (!taken.contains(candidate.toLowerCase())) return candidate;
  }
}
