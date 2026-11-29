import 'track_info.dart';

/// A row already in our database, reduced to what the diff needs.
class ExistingTrack {
  const ExistingTrack({
    required this.trackId,
    required this.sourceId,
    required this.dateModifiedMs,
    required this.sizeBytes,
    required this.fingerprint,
    required this.missing,
  });

  /// Our stable id (UUID). Playlists/favourites/play counts reference this.
  final String trackId;
  final String sourceId;
  final int dateModifiedMs;
  final int sizeBytes;
  final String fingerprint;

  /// True when the file disappeared in an earlier scan. Missing rows are kept
  /// (hidden in the UI) so a file that comes back — e.g. after a move — is
  /// re-linked to its playlists and stats instead of becoming a new track.
  final bool missing;
}

/// Which tracks to fetch full metadata for, after the cheap stamp pass.
class FetchPlan {
  const FetchPlan({required this.toFetch, required this.vanished});

  /// Source ids that are new or changed since the last scan.
  final List<String> toFetch;

  /// Present rows whose source id is no longer reported by the platform.
  final List<ExistingTrack> vanished;
}

/// Library rules the user controls.
class LibraryFilter {
  const LibraryFilter({
    this.excludedFolders = const [],
    this.minDurationMs = 30000,
  });

  final List<String> excludedFolders;
  final int minDurationMs;

  bool accepts(TrackInfo t) {
    if (t.durationMs < minDurationMs) return false;
    final folder = _norm(t.folder);
    for (final ex in excludedFolders) {
      final e = _norm(ex);
      if (folder == e || folder.startsWith('$e/')) return false;
    }
    return true;
  }

  /// Stable string so we can detect "rules changed → re-evaluate everything".
  String get signature =>
      '$minDurationMs;${(excludedFolders.map(_norm).toList()..sort()).join('|')}';

  static String _norm(String p) {
    var s = p.replaceAll('\\', '/');
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s.toLowerCase();
  }
}

/// Result of a scan, ready to be written to the database in one transaction.
class LibraryDiff {
  const LibraryDiff({
    required this.inserts,
    required this.updates,
    required this.markMissing,
    required this.removeFiltered,
  });

  /// New tracks with freshly generated ids.
  final Map<String, TrackInfo> inserts;

  /// Existing track id → new metadata (changed tags, moved file, or a
  /// previously-missing file that came back).
  final Map<String, TrackInfo> updates;

  /// Track ids whose file is gone.
  final List<String> markMissing;

  /// Track ids that now fail the user's filter (excluded folder / too short).
  final List<String> removeFiltered;

  bool get isEmpty =>
      inserts.isEmpty &&
      updates.isEmpty &&
      markMissing.isEmpty &&
      removeFiltered.isEmpty;

  @override
  String toString() =>
      'LibraryDiff(+${inserts.length} ~${updates.length} '
      '-${markMissing.length} filtered:${removeFiltered.length})';
}

/// Pass 1: compare cheap stamps against the DB.
///
/// [forceAll] re-fetches every row, used when the filter rules changed or the
/// index format version was bumped.
FetchPlan planFetch(
  Iterable<ExistingTrack> existing,
  Iterable<TrackStamp> stamps, {
  bool forceAll = false,
}) {
  final present = <String, ExistingTrack>{
    for (final e in existing)
      if (!e.missing) e.sourceId: e,
  };
  final seen = <String>{};
  final toFetch = <String>[];
  for (final s in stamps) {
    seen.add(s.sourceId);
    final e = present[s.sourceId];
    if (forceAll ||
        e == null ||
        e.dateModifiedMs != s.dateModifiedMs ||
        e.sizeBytes != s.sizeBytes) {
      toFetch.add(s.sourceId);
    }
  }
  final vanished = [
    for (final e in present.values)
      if (!seen.contains(e.sourceId)) e,
  ];
  return FetchPlan(toFetch: toFetch, vanished: vanished);
}

/// Pass 2: given full metadata for [FetchPlan.toFetch], decide inserts,
/// updates (incl. moves) and removals.
LibraryDiff resolveDiff({
  required Iterable<ExistingTrack> existing,
  required FetchPlan plan,
  required Iterable<TrackInfo> fetched,
  required LibraryFilter filter,
  required String Function() newId,
}) {
  final bySource = <String, ExistingTrack>{
    for (final e in existing)
      if (!e.missing) e.sourceId: e,
  };

  // Candidates a "new" file can be re-linked to: rows that vanished in this
  // scan plus rows that went missing earlier. Grouped by fingerprint; a list
  // because duplicates (same song in two folders) are possible.
  final relinkPool = <String, List<ExistingTrack>>{};
  void addToPool(ExistingTrack e) => (relinkPool[e.fingerprint] ??= []).add(e);
  for (final e in plan.vanished) {
    addToPool(e);
  }
  for (final e in existing) {
    if (e.missing) addToPool(e);
  }

  final inserts = <String, TrackInfo>{};
  final updates = <String, TrackInfo>{};
  final removeFiltered = <String>[];
  final relinked = <String>{};

  for (final t in fetched) {
    final current = bySource[t.sourceId];
    if (!filter.accepts(t)) {
      if (current != null) removeFiltered.add(current.trackId);
      continue;
    }
    if (current != null) {
      updates[current.trackId] = t;
      continue;
    }
    final candidates = relinkPool[t.fingerprint];
    if (candidates != null && candidates.isNotEmpty) {
      final match = candidates.removeAt(0);
      relinked.add(match.trackId);
      updates[match.trackId] = t;
    } else {
      inserts[newId()] = t;
    }
  }

  final markMissing = [
    for (final v in plan.vanished)
      if (!relinked.contains(v.trackId)) v.trackId,
  ];

  return LibraryDiff(
    inserts: inserts,
    updates: updates,
    markMissing: markMissing,
    removeFiltered: removeFiltered,
  );
}
