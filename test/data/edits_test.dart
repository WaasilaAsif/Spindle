import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/data/db/collections.dart';
import 'package:spindle/data/db/database.dart';
import 'package:spindle/data/db/edits.dart';
import 'package:spindle/domain/library/library_diff.dart';
import 'package:spindle/domain/library/track_info.dart';

import '../domain/library_diff_test.dart' show info;

LibraryDiff diff({
  Map<String, TrackInfo> ins = const {},
  Map<String, TrackInfo> upd = const {},
}) => LibraryDiff(
  inserts: ins,
  updates: upd,
  markMissing: const [],
  removeFiltered: const [],
);

void main() {
  late AppDatabase db;
  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.applyDiff(diff(ins: {'a': info('ms:1', title: 'Orig')}), nowMs: 1);
  });
  tearDown(() => db.close());

  Future<Track> row() async => (await db.watchSongs().first).single;

  test('edit shows immediately and survives a rescan of the file', () async {
    await db.saveEdits([
      'a',
    ], const TrackEdit(artist: 'Fixed', genre: 'Gym, Pop'));
    expect((await row()).artist, 'Fixed');
    // Rescan writes the raw file tags again; the edit must be re-applied.
    await db.applyDiff(
      diff(upd: {'a': info('ms:1', title: 'Orig', mod: 9)}),
      nowMs: 2,
    );
    final r = await row();
    expect(r.artist, 'Fixed');
    expect(r.genre, 'Gym, Pop');
    expect(r.fingerprint, info('ms:1', title: 'Orig').fingerprint); // raw
  });

  test('edits merge field by field', () async {
    await db.saveEdits(['a'], const TrackEdit(title: 'New'));
    await db.saveEdits(['a'], const TrackEdit(album: 'LP'));
    final e = await db.editFor('a');
    expect(e!.title, 'New');
    expect(e.album, 'LP');
  });

  test('album edit regroups the album key', () async {
    final before = (await row()).albumKey;
    await db.saveEdits(['a'], const TrackEdit(album: 'Other'));
    expect((await row()).albumKey, isNot(before));
  });

  test('reset drops edits and marks row for re-read', () async {
    await db.saveEdits(['a'], const TrackEdit(artist: 'X', artPath: '/c.jpg'));
    await db.resetEdits(['a']);
    expect(await db.editFor('a'), isNull);
    final r = await row();
    expect(r.dateModifiedMs, 0);
    expect(r.artOverride, isNull);
  });

  test('genres group split tags case-insensitively', () async {
    await db.applyDiff(diff(ins: {'b': info('ms:2', title: 'B')}), nowMs: 1);
    await db.saveEdits(['a'], const TrackEdit(genre: 'Gym, Pop'));
    await db.saveEdits(['b'], const TrackEdit(genre: 'gym'));
    final g = await db.watchGenres().first;
    expect(g.keys, ['Gym', 'Pop']);
    expect(g['Gym']!.length, 2);
  });

  test('listen events join current metadata', () async {
    await db.recordListen('a', 1000, 60000);
    await db.saveEdits(['a'], const TrackEdit(artist: 'Edited'));
    final ev = await db.watchListenEvents(0).first;
    expect(ev.single.artist, 'Edited');
    expect(ev.single.listenedMs, 60000);
    expect(await db.watchListenEvents(5000).first, isEmpty);
  });

  test('album cover is separate from song covers', () async {
    await db.saveEdits(['a'], const TrackEdit(artPath: '/song.jpg'));
    final key = (await row()).albumKey;
    await db.setAlbumCover(key, '/album.jpg');
    expect((await row()).artOverride, '/song.jpg'); // song untouched
    expect((await db.watchAlbums().first).single.artOverride, '/album.jpg');
    expect(await db.albumCover(key), '/album.jpg');
  });

  test('removing a song cover clears it', () async {
    await db.saveEdits(['a'], const TrackEdit(artPath: '/song.jpg'));
    await db.saveEdits(['a'], const TrackEdit(artPath: ''));
    expect((await row()).artOverride, isNull);
  });
}
