import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/data/db/database.dart';
import 'package:spindle/domain/library/library_diff.dart';

import '../domain/library_diff_test.dart' show info;

void main() {
  late AppDatabase db;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });
  tearDown(() => db.close());

  LibraryDiff inserts(Map<String, dynamic> m) => LibraryDiff(
    inserts: m.cast(),
    updates: const {},
    markMissing: const [],
    removeFiltered: const [],
  );

  test('applyDiff inserts and songs are sorted case-insensitively', () async {
    await db.applyDiff(
      inserts({
        '1': info('ms:1', title: 'beta'),
        '2': info('ms:2', title: 'Alpha'),
        '3': info('ms:3', title: 'charlie'),
      }),
      nowMs: 1,
    );
    final songs = await db.watchSongs().first;
    expect(songs.map((s) => s.title), ['Alpha', 'beta', 'charlie']);
  });

  test('missing tracks are hidden but kept', () async {
    await db.applyDiff(inserts({'1': info('ms:1')}), nowMs: 1);
    await db.applyDiff(
      const LibraryDiff(
        inserts: {},
        updates: {},
        markMissing: ['1'],
        removeFiltered: [],
      ),
      nowMs: 2,
    );
    expect(await db.watchSongs().first, isEmpty);
    final all = await db.existingForDiff();
    expect(all.single.missing, isTrue);
  });

  test('update via relink clears missing and keeps id', () async {
    await db.applyDiff(inserts({'1': info('ms:1')}), nowMs: 1);
    await db.applyDiff(
      LibraryDiff(
        inserts: const {},
        updates: {'1': info('ms:9', folder: 'Music/New')},
        markMissing: const [],
        removeFiltered: const [],
      ),
      nowMs: 2,
    );
    final songs = await db.watchSongs().first;
    expect(songs.single.id, '1');
    expect(songs.single.sourceId, 'ms:9');
    expect(songs.single.folder, 'Music/New');
  });

  test('albums group by album name + folder when no album artist', () async {
    await db.applyDiff(
      inserts({
        '1': info('ms:1', title: 'a', folder: 'Music/X'),
        '2': info('ms:2', title: 'b', folder: 'Music/X'),
        '3': info('ms:3', title: 'c', folder: 'Music/Y'),
      }),
      nowMs: 1,
    );
    final albums = await db.watchAlbums().first;
    expect(albums.map((a) => a.trackCount).toList()..sort(), [1, 2]);
    final folders = await db.watchFolders().first;
    expect(folders.map((f) => f.path), ['Music/X', 'Music/Y']);
  });

  test('settings and excluded folders round-trip', () async {
    await db.setValue('k', 'v');
    await db.setValue('k', 'v2');
    expect(await db.getValue('k'), 'v2');
    await db.addExcludedFolder('WhatsApp', 1);
    expect(await db.excludedFolderList(), ['WhatsApp']);
    await db.removeExcludedFolder('WhatsApp');
    expect(await db.excludedFolderList(), isEmpty);
  });
}
