import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/extraction/extract_screen.dart';
import '../ui/collections/collection_screen.dart';
import '../ui/collections/playlists_screen.dart';
import '../ui/edit/edit_screen.dart';
import '../ui/home/home_screen.dart';
import '../ui/library/library_screen.dart';
import '../ui/library/track_list_screen.dart';
import '../ui/player/equalizer_screen.dart';
import '../ui/player/now_playing_screen.dart';
import '../ui/rewind/rewind_screen.dart';
import '../ui/search/search_screen.dart';
import '../ui/settings/settings_screen.dart';
import '../theme/tokens.dart';
import 'collection_providers.dart';

/// Top-level tabs, in bottom-bar order.
const tabOrder = ['/home', '/library', '/search', '/playlists'];

/// Routes use query parameters for ids because album/artist keys contain
/// `|` and `:`; go_router handles the URL encoding.
final appRouter = GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(path: '/', redirect: (_, _) => '/home'),
    // go_router note: StatefulShellRoute keeps one Navigator per tab (like a
    // back stack per tab), so switching tabs keeps scroll position/history.
    StatefulShellRoute(
      builder: (_, _, shell) => _TabsScaffold(shell: shell),
      // Like indexedStack (tabs keep their state), but the incoming tab
      // fades and settles in instead of snapping.
      navigatorContainerBuilder: (_, shell, children) =>
          _FadeThroughTabs(index: shell.currentIndex, children: children),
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
      // Slides up from the mini player, like a sheet.
      pageBuilder: (context, _) => CustomTransitionPage(
        fullscreenDialog: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        child: const NowPlayingScreen(),
        transitionsBuilder: (context, anim, _, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curved = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
      ),
    ),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    GoRoute(path: '/equalizer', builder: (_, _) => const EqualizerScreen()),
    GoRoute(path: '/extract', builder: (_, _) => const ExtractScreen()),
    GoRoute(path: '/rewind', builder: (_, _) => const RewindScreen()),
    GoRoute(
      path: '/edit',
      builder: (_, s) => EditScreen(
        trackIds: s.uri.queryParameters['ids']!.split(','),
        albumKey: s.uri.queryParameters['album'],
      ),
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

/// Tab pages only hold the per-tab navigators; the nav bar and mini player
/// live in [PlayerShell] so they stay put while detail pages slide in.
class _TabsScaffold extends StatelessWidget {
  _TabsScaffold({required this.shell}) {
    _shell = shell;
  }
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => shell;
}

StatefulNavigationShell? _shell;
var _lastTab = 0;

/// Which tab the bottom bar highlights for [path]. Detail pages keep the
/// tab they were opened from highlighted.
int tabIndexFor(String path) {
  final i = tabOrder.indexOf(path);
  if (i >= 0) _lastTab = i;
  return _lastTab;
}

/// Switches tab, closing any detail pages on top. Tapping the current tab
/// again returns to its first page.
void goTab(int i, {required bool onTabPage}) {
  final shell = _shell;
  if (shell == null) return appRouter.go(tabOrder[i]);
  final again = i == shell.currentIndex;
  shell.goBranch(i, initialLocation: again && onTabPage);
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

/// Edit songs; with [albumKey], the cover is the album's own cover.
String editRoute(List<String> trackIds, {String? albumKey}) => Uri(
  path: '/edit',
  queryParameters: {'ids': trackIds.join(','), 'album': ?albumKey},
).toString();
String genreRoute(String name) =>
    Uri(path: '/genre', queryParameters: {'name': name}).toString();

/// Keeps every tab alive (like IndexedStack) and fades the selected one in
/// with a slight scale — Material's "fade through". Each child always gets
/// the same wrapper widgets, so switching never rebuilds a tab's state.
class _FadeThroughTabs extends StatefulWidget {
  const _FadeThroughTabs({required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  State<_FadeThroughTabs> createState() => _FadeThroughTabsState();
}

class _FadeThroughTabsState extends State<_FadeThroughTabs>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(_FadeThroughTabs old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    _c.duration = t.motionMedium; // zero with "Remove animations"
    final fade = CurvedAnimation(parent: _c, curve: t.curve);
    final scale = Tween(begin: 0.97, end: 1.0).animate(fade);
    const still = AlwaysStoppedAnimation(1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          Offstage(
            offstage: i != widget.index,
            child: TickerMode(
              enabled: i == widget.index,
              child: FadeTransition(
                opacity: i == widget.index ? fade : still,
                child: ScaleTransition(
                  scale: i == widget.index ? scale : still,
                  child: widget.children[i],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
