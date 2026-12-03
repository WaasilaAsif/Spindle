import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/database.dart';
import '../data/db/edits.dart';
import '../data/library/indexer.dart';
import '../platform/library_api.g.dart';
import '../theme/presets.dart';

// Dart/Riverpod note: a "provider" is a lazily-created, app-wide singleton
// (think Hilt @Singleton + a ViewModel's StateFlow). Widgets `ref.watch` them
// and rebuild when the value changes. `overrideWith` swaps them in tests.

/// Overridden in main() with the instance opened before runApp.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

final libraryApiProvider = Provider((ref) => LibraryHostApi());
final artworkApiProvider = Provider((ref) => ArtworkHostApi());
final documentsApiProvider = Provider((ref) => DocumentsHostApi());

final indexerProvider = Provider((ref) {
  return LibraryIndexer(
    ref.watch(databaseProvider),
    ref.watch(libraryApiProvider),
  );
});

final scanStatusProvider = StreamProvider<ScanStatus>((ref) {
  final status = ref.watch(indexerProvider).status;
  final controller = StreamController<ScanStatus>();
  void onChange() => controller.add(status.value);
  controller.add(status.value);
  status.addListener(onChange);
  ref.onDispose(() {
    status.removeListener(onChange);
    controller.close();
  });
  return controller.stream;
});

final songsProvider = StreamProvider<List<Track>>(
  (ref) => ref.watch(databaseProvider).watchSongs(),
);
final albumsProvider = StreamProvider<List<AlbumRow>>(
  (ref) => ref.watch(databaseProvider).watchAlbums(),
);
final artistsProvider = StreamProvider<List<ArtistRow>>(
  (ref) => ref.watch(databaseProvider).watchArtists(),
);
final foldersProvider = StreamProvider<List<FolderRow>>(
  (ref) => ref.watch(databaseProvider).watchFolders(),
);
final excludedFoldersProvider = StreamProvider<List<String>>(
  (ref) => ref.watch(databaseProvider).watchExcludedFolders(),
);

final albumTracksProvider = StreamProvider.family<List<Track>, String>(
  (ref, key) => ref.watch(databaseProvider).watchAlbumTracks(key),
);
final albumCoverProvider = StreamProvider.family<String?, String>(
  (ref, key) => ref.watch(databaseProvider).watchAlbumCover(key),
);
final artistTracksProvider = StreamProvider.family<List<Track>, String>(
  (ref, key) => ref.watch(databaseProvider).watchArtistTracks(key),
);
final folderTracksProvider = StreamProvider.family<List<Track>, String>(
  (ref, path) => ref.watch(databaseProvider).watchFolderTracks(path),
);

// ------------------------------------------------------------------ theme

const kThemeKey = 'ui.themePreset';

/// Initial preset id, read from the DB before runApp so the first frame is
/// already in the right theme (no flash).
final initialThemeIdProvider = Provider<String?>((ref) => null);

/// Selected preset id. [Presets.followSystemId] = Minimal light/dark by system.
class ThemeController extends Notifier<String> {
  @override
  String build() => ref.read(initialThemeIdProvider) ?? Presets.followSystemId;

  Future<void> select(String presetId) async {
    state = presetId;
    await ref.read(databaseProvider).setValue(kThemeKey, presetId);
  }
}

final themeProvider = NotifierProvider<ThemeController, String>(
  ThemeController.new,
);

final genresProvider = StreamProvider<Map<String, List<Track>>>(
  (ref) => ref.watch(databaseProvider).watchGenres(),
);

/// Songs tagged with one genre (case-insensitive).
final genreTracksProvider = Provider.family<AsyncValue<List<Track>>, String>(
  (ref, name) => ref
      .watch(genresProvider)
      .whenData(
        (m) =>
            m.entries
                .where((e) => e.key.toLowerCase() == name.toLowerCase())
                .firstOrNull
                ?.value ??
            const [],
      ),
);
