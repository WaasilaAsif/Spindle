import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/domain/library/library_diff.dart';
import 'package:spindle/domain/library/track_info.dart';

TrackInfo info(
  String sourceId, {
  String title = 'Song',
  String folder = 'Music',
  int mod = 1,
  int size = 1000,
  int durationMs = 200000,
}) => TrackInfo(
  sourceId: sourceId,
  uri: 'content://media/$sourceId',
  folder: folder,
  fileName: '$title.mp3',
  title: title,
  artist: 'Artist',
  album: 'Album',
  albumArtist: '',
  albumSourceId: 'ms:1',
  durationMs: durationMs,
  sizeBytes: size,
  mimeType: 'audio/mpeg',
  dateAddedMs: 0,
  dateModifiedMs: mod,
);

ExistingTrack existing(String trackId, TrackInfo t, {bool missing = false}) =>
    ExistingTrack(
      trackId: trackId,
      sourceId: t.sourceId,
      dateModifiedMs: t.dateModifiedMs,
      sizeBytes: t.sizeBytes,
      fingerprint: t.fingerprint,
      missing: missing,
    );

TrackStamp stamp(TrackInfo t) =>
    TrackStamp(t.sourceId, t.dateModifiedMs, t.sizeBytes);

/// Runs both passes, fetching from [onDevice] as the platform would.
LibraryDiff scan(
  List<ExistingTrack> db,
  List<TrackInfo> onDevice, {
  LibraryFilter filter = const LibraryFilter(minDurationMs: 0),
  bool forceAll = false,
}) {
  final plan = planFetch(db, onDevice.map(stamp), forceAll: forceAll);
  final byId = {for (final t in onDevice) t.sourceId: t};
  var n = 0;
  return resolveDiff(
    existing: db,
    plan: plan,
    fetched: [for (final id in plan.toFetch) byId[id]!],
    filter: filter,
    newId: () => 'new-${n++}',
  );
}

void main() {
  group('planFetch', () {
    test('unchanged rows are not re-fetched', () {
      final a = info('ms:1');
      final plan = planFetch([existing('A', a)], [stamp(a)]);
      expect(plan.toFetch, isEmpty);
      expect(plan.vanished, isEmpty);
    });

    test('changed mtime or size triggers a fetch', () {
      final a = info('ms:1');
      final b = info('ms:2');
      final plan = planFetch(
        [existing('A', a), existing('B', b)],
        [stamp(info('ms:1', mod: 2)), stamp(info('ms:2', size: 5))],
      );
      expect(plan.toFetch, ['ms:1', 'ms:2']);
    });

    test('forceAll fetches everything', () {
      final a = info('ms:1');
      expect(
        planFetch([existing('A', a)], [stamp(a)], forceAll: true).toFetch,
        ['ms:1'],
      );
    });
  });

  group('resolveDiff', () {
    test('first scan inserts everything', () {
      final d = scan([], [info('ms:1', title: 'a'), info('ms:2', title: 'b')]);
      expect(d.inserts, hasLength(2));
      expect(d.updates, isEmpty);
    });

    test('deleted file is marked missing, not deleted', () {
      final d = scan([existing('A', info('ms:1'))], []);
      expect(d.markMissing, ['A']);
      expect(d.inserts, isEmpty);
    });

    test('moved file keeps its track id', () {
      final before = info('ms:1', folder: 'Download');
      final after = info('ms:99', folder: 'Music/Albums');
      final d = scan([existing('A', before)], [after]);
      expect(d.inserts, isEmpty);
      expect(d.markMissing, isEmpty);
      expect(d.updates.keys, ['A']);
      expect(d.updates['A']!.folder, 'Music/Albums');
    });

    test('file that went missing earlier is re-linked when it returns', () {
      final t = info('ms:1');
      final d = scan([existing('A', t, missing: true)], [info('ms:7')]);
      expect(d.updates.keys, ['A']);
      expect(d.inserts, isEmpty);
    });

    test('duplicates re-link one-to-one', () {
      final a = info('ms:1', folder: 'x');
      final b = info('ms:2', folder: 'y'); // same tags/size → same fingerprint
      final d = scan(
        [existing('A', a), existing('B', b)],
        [info('ms:3'), info('ms:4')],
      );
      expect(d.updates.keys.toSet(), {'A', 'B'});
      expect(d.inserts, isEmpty);
    });

    test('tag edit updates in place', () {
      final d = scan(
        [existing('A', info('ms:1'))],
        [info('ms:1', title: 'New title', mod: 2)],
      );
      expect(d.updates['A']!.title, 'New title');
    });

    test('excluded folder removes existing and skips new', () {
      const filter = LibraryFilter(
        excludedFolders: ['WhatsApp'],
        minDurationMs: 0,
      );
      final d = scan(
        [existing('A', info('ms:1', folder: 'WhatsApp/Media/Audio'))],
        [
          info('ms:1', folder: 'WhatsApp/Media/Audio'),
          info('ms:2', title: 'n', folder: 'WhatsApp/x'),
          info('ms:3', title: 'k', folder: 'WhatsAppBackup'), // not a subfolder
        ],
        filter: filter,
        forceAll: true,
      );
      expect(d.removeFiltered, ['A']);
      expect(d.inserts.values.map((t) => t.sourceId), ['ms:3']);
    });

    test('minimum duration filter', () {
      const filter = LibraryFilter(minDurationMs: 30000);
      final d = scan([], [
        info('ms:1', title: 'short', durationMs: 5000),
        info('ms:2', title: 'long', durationMs: 31000),
      ], filter: filter);
      expect(d.inserts.values.map((t) => t.title), ['long']);
    });
  });

  test('filter signature is order/case/slash insensitive', () {
    const a = LibraryFilter(excludedFolders: ['A/b/', 'c']);
    const b = LibraryFilter(excludedFolders: ['C', 'a\\B']);
    expect(a.signature, b.signature);
  });
}
