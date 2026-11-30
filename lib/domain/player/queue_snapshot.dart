import 'dart:convert';

enum RepeatMode { off, all, one }

/// What gets persisted so playback can resume (paused) where it left off.
/// Pure Dart: survives app kills via the key/value table, and is the format a
/// phase-2 sync would exchange.
class QueueSnapshot {
  const QueueSnapshot({
    required this.trackIds,
    required this.index,
    required this.positionMs,
    this.shuffle = false,
    this.repeat = RepeatMode.off,
  });

  final List<String> trackIds;
  final int index;
  final int positionMs;
  final bool shuffle;
  final RepeatMode repeat;

  static const empty = QueueSnapshot(trackIds: [], index: 0, positionMs: 0);
  bool get isEmpty => trackIds.isEmpty;

  String toJson() => jsonEncode({
    'v': 1,
    'ids': trackIds,
    'i': index,
    'pos': positionMs,
    'sh': shuffle,
    'rp': repeat.name,
  });

  /// Tolerant: anything malformed yields [empty] instead of crashing startup.
  static QueueSnapshot fromJson(String? s) {
    if (s == null || s.isEmpty) return empty;
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return QueueSnapshot(
        trackIds: (m['ids'] as List).cast<String>(),
        index: m['i'] as int,
        positionMs: m['pos'] as int,
        shuffle: m['sh'] as bool? ?? false,
        repeat: RepeatMode.values.asNameMap()[m['rp']] ?? RepeatMode.off,
      );
    } catch (_) {
      return empty;
    }
  }

  /// Drops tracks that no longer exist (deleted/hidden since last run) and
  /// keeps pointing at the same song if it survived. If the current song is
  /// gone, the next surviving song is selected from the start.
  QueueSnapshot restrictTo(Set<String> available) {
    final kept = <String>[];
    var newIndex = -1;
    for (var i = 0; i < trackIds.length; i++) {
      final id = trackIds[i];
      if (!available.contains(id)) continue;
      if (i == index) newIndex = kept.length;
      if (newIndex == -1 && i > index) newIndex = kept.length;
      kept.add(id);
    }
    if (kept.isEmpty) return empty;
    final currentSurvived =
        index < trackIds.length && available.contains(trackIds[index]);
    if (newIndex == -1) newIndex = 0; // only earlier tracks survived
    return QueueSnapshot(
      trackIds: kept,
      index: newIndex,
      positionMs: currentSurvived ? positionMs : 0,
      shuffle: shuffle,
      repeat: repeat,
    );
  }
}

/// "Previous" behaves like every music player: restart the song if we're more
/// than 3 s in, otherwise go to the previous track.
bool shouldRestartInsteadOfPrevious(Duration position) =>
    position > const Duration(seconds: 3);
