import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../player/player_providers.dart';
import '../ui/collections/collection_screen.dart';
import '../ui/collections/playlists_screen.dart';
import '../ui/edit/edit_screen.dart';
import '../ui/home/home_screen.dart';
import '../ui/library/library_screen.dart';
import '../ui/library/track_list_screen.dart';
import '../ui/player/mini_player.dart';
import '../ui/player/now_playing_screen.dart';
import '../ui/rewind/rewind_screen.dart';
import '../ui/search/search_screen.dart';
import '../ui/settings/settings_screen.dart';
import 'collection_providers.dart';

/// Top-level tabs. The mini player for these is drawn by [_TabsScaffold]
/// (above the nav bar); [PlayerShell] handles it everywhere else.
const tabPaths = {'/home', '/library', '/search', '/playlists'};

/// Routes use query parameters for ids because album/artist keys contain
/// `|` and `:`; go_router handles the URL encoding.
final appRouter = GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(path: '/', redirect: (_, _) => '/home'),
    // go_router note: StatefulShellRoute keeps one Navigator per tab (like a
    // back stack per tab), so switching tabs keeps scroll position/history.
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => _TabsScaffold(shell: shell),
      branches: [
        _branch('/home', const HomeScreen()),
        _branch('/library', const LibraryScreen()),
        _branch('/search', const SearchScreen()),
        _branch('/playlists', const PlaylistsScreen()),
      ],
    ),
    GoRoute(
      path: '/album',
      builder: (_, s) => TrackListScreen.album(
        albumKey: s.uri.queryParameters['key']!,
        title: s.uri.queryParameters['title'] ?? '',
      ),
    ),
    GoRoute(
      path: '/artist',
      builder: (_, s) => TrackListScreen.artist(
        artistKey: s.uri.queryParameters['key']!,
        title: s.uri.queryParameters['title'] ?? '',
      ),
    ),
    GoRoute(
      path: '/folder',
      builder: (_, s) =>
          TrackListScreen.folder(path: s.uri.queryParameters['path']!),
    ),
    GoRoute(
      path: '/playlist',
      builder: (_, s) =>
          CollectionScreen.playlist(playlistId: s.uri.queryParameters['id']!),
    ),
    GoRoute(
      path: '/smart',
      builder: (_, s) => CollectionScreen.smart(
        smart: SmartList.values.byName(s.uri.queryParameters['kind']!),
      ),
    ),
    GoRoute(
      path: '/player',
      pageBuilder: (_, _) =>
          const MaterialPage(fullscreenDialog: true, child: NowPlayingScreen()),
    ),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    GoRoute(path: '/rewind', builder: (_, _) => const RewindScreen()),
    GoRoute(
      path: '/edit',
      builder: (_, s) =>
          EditScreen(trackIds: s.uri.queryParameters['ids']!.split(',')),
    ),
    GoRoute(
      path: '/genre',
      builder: (_, s) =>
          TrackListScreen.genre(name: s.uri.queryParameters['name']!),
    ),
  ],
);

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (_, _) => screen)],
);

class _TabsScaffold extends ConsumerWidget {
  const _TabsScaffold({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasItem = ref.watch(mediaItemProvider).value != null;
    return Scaffold(
      body: shell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasItem) const MiniPlayer(),
          NavigationBar(
            selectedIndex: shell.currentIndex,
            // Tapping the current tab again returns to its first page.
            onDestinationSelected: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music_rounded),
                label: 'Library',
              ),
              NavigationDestination(
                icon: Icon(Icons.search_rounded),
                label: 'Search',
              ),
              NavigationDestination(
                icon: Icon(Icons.queue_music_outlined),
                selectedIcon: Icon(Icons.queue_music_rounded),
                label: 'Playlists',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String albumRoute(String key, String title) => Uri(
  path: '/album',
  queryParameters: {'key': key, 'title': title},
).toString();
String artistRoute(String key, String title) => Uri(
  path: '/artist',
  queryParameters: {'key': key, 'title': title},
).toString();
String folderRoute(String path) =>
    Uri(path: '/folder', queryParameters: {'path': path}).toString();
String playlistRoute(String id) =>
    Uri(path: '/playlist', queryParameters: {'id': id}).toString();
String smartRoute(SmartList s) =>
    Uri(path: '/smart', queryParameters: {'kind': s.name}).toString();
String editRoute(List<String> trackIds) =>
    Uri(path: '/edit', queryParameters: {'ids': trackIds.join(',')}).toString();
String genreRoute(String name) =>
    Uri(path: '/genre', queryParameters: {'name': name}).toString();
