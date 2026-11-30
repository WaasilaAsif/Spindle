import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spindle/data/db/collections.dart';
import 'package:spindle/data/db/database.dart';
import 'package:spindle/domain/library/library_diff.dart';

import '../domain/library_diff_test.dart' show info;

void main() {
  late AppDatabase db;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.applyDiff(
      LibraryDiff(
        inserts: {
          'a': info('ms:1', title: 'Alpha'),
          'b': info('ms:2', title: 'Beta'),
          'c': info('ms:3', title: 'Gamma'),
        },
        updates: const {},
        markMissing: const [],
        removeFiltered: const [],
      ),
      nowMs: 1,
    );
  });
  tearDown(() => db.close());

  Future<List<String>> titles(String pl) async => [
    for (final i in await db.watchPlaylistItems(pl).first) i.track.title,
  ];

  test('create, add (duplicates allowed), reorder, remove', () async {
    final pl = await db.createPlaylist(' Road  trip ');
    await db.addToPlaylist(pl, ['a', 'b']);
    await db.addToPlaylist(pl, ['c', 'a']);
    expect(await titles(pl), ['Alpha', 'Beta', 'Gamma', 'Alpha']);

    await db.movePlaylistEntry(pl, 2, 0);
    expect(await titles(pl), ['Gamma', 'Alpha', 'Beta', 'Alpha']);

    final items = await db.watchPlaylistItems(pl).first;
    await db.removeFromPlaylist(pl, items[1].entryId);
    expect(await titles(pl), ['Gamma', 'Beta', 'Alpha']);

    final rows = await db.watchPlaylists().first;
    expect(rows.single.name, 'Road trip');
    expect(rows.single.trackCount, 3);
  });

  test('names are de-duplicated and delete removes entries', () async {
    final p1 = await db.createPlaylist('Chill');
    await db.createPlaylist('chill');
    expect((await db.watchPlaylists().first).map((p) => p.name).toSet(), {
      'Chill',
      'chill 2',
    });
    await db.addToPlaylist(p1, ['a']);
    await db.deletePlaylist(p1);
    expect(await db.watchPlaylistItems(p1).first, isEmpty);
  });

  test('favourites toggle', () async {
    await db.toggleFavorite('b');
    expect(await db.watchIsFavorite('b').first, isTrue);
    expect((await db.watchFavorites().first).single.title, 'Beta');
    await db.toggleFavorite('b');
    expect(await db.watchFavorites().first, isEmpty);
  });

  test('play counts order most played', () async {
    await db.recordPlay('c');
    await db.recordPlay('c');
    await db.recordPlay('a');
    expect((await db.watchMostPlayed().first).map((t) => t.title), [
      'Gamma',
      'Alpha',
    ]);
  });

  test('search matches every word across fields', () async {
    expect((await db.searchTracks('gam')).single.title, 'Gamma');
    expect(await db.searchTracks('gamma zzz'), isEmpty);
    expect((await db.searchTracks('artist alpha')).single.title, 'Alpha');
    expect(await db.searchTracks('  '), isEmpty);
  });
}
