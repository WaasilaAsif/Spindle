import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../domain/library/library_diff.dart';
import '../../domain/library/track_info.dart';
import '../../platform/library_api.g.dart';
import '../db/database.dart';

/// Bump when the scanner starts extracting new fields, to force a full re-read.
const _indexVersion = '2'; // 2: genre

const kMinDurationKey = 'library.minDurationMs';
const _filterSigKey = 'scan.filterSig';
const _versionKey = 'scan.version';
const _lastScanKey = 'scan.lastMs';
const _defaultsSeededKey = 'library.defaultExclusionsSeeded';

/// Hidden on first run (chat audio and recordings aren't music). They appear
/// under Settings → Hidden folders, so the user can bring them back.
const defaultExcludedFolders = [
  'Android/media/com.whatsapp',
  'Android/media/com.whatsapp.w4b',
  'Recordings',
  'Call',
];

@immutable
class ScanStatus {
  const ScanStatus({
    this.running = false,
    this.lastDiff,
    this.lastDurationMs,
    this.error,
  });
  final bool running;
  final LibraryDiff? lastDiff;
  final int? lastDurationMs;
  final Object? error;
}

/// Keeps the database in sync with the device library.
///
/// Two-pass incremental scan: (1) fetch only id/mtime/size for every file —
/// cheap even for 10k files; (2) fetch full metadata just for new/changed
/// rows. Concurrent requests coalesce into one follow-up scan.
class LibraryIndexer {
  LibraryIndexer(this._db, this._api);

  final AppDatabase _db;
  final LibraryHostApi _api;
  static const _uuid = Uuid();

  final status = ValueNotifier(const ScanStatus());
  bool _running = false;
  bool _rerun = false;
  bool _rerunForce = false;

  Future<void> scan({bool forceAll = false}) async {
    if (_running) {
      _rerun = true;
      _rerunForce |= forceAll;
      return;
    }
    _running = true;
    final sw = Stopwatch()..start();
    try {
      var force = forceAll;
      do {
        _rerun = false;
        await _scanOnce(force);
        force = _rerunForce;
        _rerunForce = false;
      } while (_rerun);
    } finally {
      _running = false;
      if (kDebugMode || kProfileMode) {
        debugPrint('[perf] library-scan ${sw.elapsedMilliseconds}ms');
      }
    }
  }

  Future<void> _scanOnce(bool forceAll) async {
    status.value = ScanStatus(
      running: true,
      lastDiff: status.value.lastDiff,
      lastDurationMs: status.value.lastDurationMs,
    );
    final sw = Stopwatch()..start();
    try {
      if (await _db.getValue(_defaultsSeededKey) == null) {
        final now = DateTime.now().millisecondsSinceEpoch;
        for (final f in defaultExcludedFolders) {
          await _db.addExcludedFolder(f, now);
        }
        await _db.setValue(_defaultsSeededKey, '1');
      }
      final filter = LibraryFilter(
        excludedFolders: await _db.excludedFolderList(),
        minDurationMs:
            int.tryParse(await _db.getValue(kMinDurationKey) ?? '') ?? 30000,
      );
      final force =
          forceAll ||
          await _db.getValue(_filterSigKey) != filter.signature ||
          await _db.getValue(_versionKey) != _indexVersion;

      final stamps = [
        for (final s in await _api.queryStamps())
          TrackStamp(s.sourceId, s.dateModifiedMs, s.sizeBytes),
      ];
      final existing = await _db.existingForDiff();
      final plan = planFetch(existing, stamps, forceAll: force);

      final fetched = plan.toFetch.isEmpty
          ? const <TrackInfo>[]
          : [for (final m in await _api.queryTracks(plan.toFetch)) _toInfo(m)];

      final diff = resolveDiff(
        existing: existing,
        plan: plan,
        fetched: fetched,
        filter: filter,
        newId: _uuid.v4,
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      if (!diff.isEmpty) await _db.applyDiff(diff, nowMs: now);
      await _db.setValue(_filterSigKey, filter.signature);
      await _db.setValue(_versionKey, _indexVersion);
      await _db.setValue(_lastScanKey, '$now');

      sw.stop();
      debugPrint(
        '[spindle] scan ${sw.elapsedMilliseconds} ms '
        '(${stamps.length} files, fetched ${fetched.length}) $diff',
      );
      status.value = ScanStatus(
        lastDiff: diff,
        lastDurationMs: sw.elapsedMilliseconds,
      );
    } catch (e, st) {
      debugPrint('[spindle] scan failed: $e\n$st');
      status.value = ScanStatus(error: e);
    }
  }

  static TrackInfo _toInfo(TrackMsg m) => TrackInfo(
    sourceId: m.sourceId,
    uri: m.uri,
    folder: m.folder,
    fileName: m.fileName,
    title: m.title,
    artist: m.artist,
    album: m.album,
    albumArtist: m.albumArtist,
    albumSourceId: m.albumSourceId,
    durationMs: m.durationMs,
    sizeBytes: m.sizeBytes,
    mimeType: m.mimeType,
    dateAddedMs: m.dateAddedMs,
    dateModifiedMs: m.dateModifiedMs,
    trackNumber: m.trackNumber,
    discNumber: m.discNumber,
    year: m.year,
    genre: m.genre,
  );
}
