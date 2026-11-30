import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/collections.dart';
import '../data/db/database.dart';
import 'providers.dart';

final playlistsProvider = StreamProvider<List<PlaylistRow>>(
  (ref) => ref.watch(databaseProvider).watchPlaylists(),
);
final playlistProvider = StreamProvider.family<Playlist?, String>(
  (ref, id) => ref.watch(databaseProvider).watchPlaylist(id),
);
final playlistItemsProvider = StreamProvider.family<List<PlaylistItem>, String>(
  (ref, id) => ref.watch(databaseProvider).watchPlaylistItems(id),
);
final favoritesProvider = StreamProvider<List<Track>>(
  (ref) => ref.watch(databaseProvider).watchFavorites(),
);
final recentlyAddedProvider = StreamProvider<List<Track>>(
  (ref) => ref.watch(databaseProvider).watchRecentlyAdded(),
);
final mostPlayedProvider = StreamProvider<List<Track>>(
  (ref) => ref.watch(databaseProvider).watchMostPlayed(),
);
final recentlyPlayedProvider = StreamProvider<List<Track>>(
  (ref) => ref.watch(databaseProvider).watchRecentlyPlayed(),
);
final isFavoriteProvider = StreamProvider.family<bool, String>(
  (ref, trackId) => ref.watch(databaseProvider).watchIsFavorite(trackId),
);

/// The three built-in "smart" lists.
enum SmartList {
  favorites('Favourites', 'Songs you hearted'),
  recent('Recently added', 'Newest files on your phone'),
  mostPlayed('Most played', 'Your top songs');

  const SmartList(this.title, this.subtitle);
  final String title;
  final String subtitle;

  StreamProvider<List<Track>> get provider => switch (this) {
    SmartList.favorites => favoritesProvider,
    SmartList.recent => recentlyAddedProvider,
    SmartList.mostPlayed => mostPlayedProvider,
  };
}
