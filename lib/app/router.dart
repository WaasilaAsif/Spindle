import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/library/library_screen.dart';
import '../ui/library/track_list_screen.dart';
import '../ui/player/now_playing_screen.dart';
import '../ui/settings/settings_screen.dart';

/// Routes use query parameters for ids because album/artist keys contain
/// `|` and `:`; go_router handles the URL encoding.
final appRouter = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, _) => const LibraryScreen()),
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
      path: '/player',
      pageBuilder: (_, _) =>
          const MaterialPage(fullscreenDialog: true, child: NowPlayingScreen()),
    ),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
  ],
);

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
