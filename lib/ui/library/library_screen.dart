import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/permissions.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/db/database.dart';
import '../../theme/tokens.dart';
import '../common/format.dart';
import '../common/insets.dart';
import '../widgets/art_thumb.dart';
import 'permission_gate.dart';
import 'track_actions.dart';
import 'track_tile.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  static const _tabs = ['Songs', 'Albums', 'Artists', 'Genres', 'Folders'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(libraryPermissionProvider);
    final t = context.tokens;
    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Header(),
              if (access == LibraryAccess.granted) ...[
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.label,
                  indicator: UnderlineTabIndicator(
                    borderSide: BorderSide(color: t.accent, width: 2.5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  labelColor: t.ink,
                  unselectedLabelColor: t.inkFaint,
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: [for (final name in _tabs) Tab(text: name)],
                ),
                const SizedBox(height: 4),
                const Expanded(
                  child: TabBarView(
                    children: [
                      _SongsView(),
                      _AlbumsView(),
                      _ArtistsView(),
                      _GenresView(),
                      _FoldersView(),
                    ],
                  ),
                ),
              ] else if (access == LibraryAccess.unknown)
                const SizedBox.shrink()
              else
                const Expanded(child: PermissionGate()),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final songs = ref.watch(songsProvider).value;
    final scanning = ref.watch(scanStatusProvider).value?.running ?? false;
    final count = songs == null ? '' : plural(songs.length, 'song');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Library', style: text.headlineLarge),
                const SizedBox(height: 6),
                AnimatedSwitcher(
                  duration: t.motionMedium,
                  child: Text(
                    scanning ? '$count  ·  checking for changes…' : count,
                    key: ValueKey(scanning),
                    style: text.labelSmall,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: Icon(Icons.tune_rounded, color: t.inkMuted),
          ),
        ],
      ),
    );
  }
}

/// Shared shell for async lists: loading, empty and data states.
class _AsyncList<T> extends StatelessWidget {
  const _AsyncList({
    required this.value,
    required this.empty,
    required this.builder,
  });
  final AsyncValue<List<T>> value;
  final String empty;
  final Widget Function(List<T>) builder;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: (items) => items.isEmpty ? _Empty(message: empty) : builder(items),
      loading: () =>
          const SizedBox.shrink(), // DB is local: avoid spinner flash
      error: (e, _) => _Empty(message: 'Something went wrong.\n$e'),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

class _SongsView extends ConsumerWidget {
  const _SongsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    return _AsyncList<Track>(
      value: ref.watch(songsProvider),
      empty: 'No songs yet.\nAdd music to your phone and it shows up here.',
      builder: (songs) => Scrollbar(
        interactive: true, // draggable thumb = fast scroll through 5k+ songs
        child: ListView.builder(
          key: const PageStorageKey('songs'),
          itemExtent: t.rowHeight,
          itemCount: songs.length,
          padding: EdgeInsets.only(bottom: bottomInset(context)),
          itemBuilder: (context, i) => TrackTile(
            track: songs[i],
            onTap: () => playFrom(ref, songs, i),
            onLongPress: () => showTrackActions(context, ref, songs[i]),
          ),
        ),
      ),
    );
  }
}

class _AlbumsView extends ConsumerWidget {
  const _AlbumsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return _AsyncList<AlbumRow>(
      value: ref.watch(albumsProvider),
      empty: 'No albums yet.',
      builder: (albums) => LayoutBuilder(
        builder: (context, box) {
          const spacing = 16.0;
          final cols = (box.maxWidth / 190).floor().clamp(2, 6);
          final cell = (box.maxWidth - 40 - spacing * (cols - 1)) / cols;
          return Scrollbar(
            interactive: true,
            child: GridView.builder(
              key: const PageStorageKey('albums'),
              padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset(context)),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: spacing,
                mainAxisSpacing: 20,
                // Two text lines under the cover; grows with the system font size.
                mainAxisExtent:
                    cell +
                    8 +
                    textLinesHeight(context, [
                      text.titleMedium?.copyWith(fontSize: 14.5),
                      text.bodyMedium?.copyWith(fontSize: 12.5),
                    ]),
              ),
              itemCount: albums.length,
              itemBuilder: (context, i) {
                final a = albums[i];
                final title = orUnknown(a.title, 'Unknown album');
                return InkWell(
                  borderRadius: BorderRadius.circular(t.radiusSm),
                  onTap: () => context.push(albumRoute(a.key, title)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArtThumb(
                        trackUri: a.artTrackUri,
                        albumSourceId: a.albumSourceId,
                        overridePath: a.artOverride,
                        size: cell,
                        label: title,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(fontSize: 14.5),
                      ),
                      Text(
                        orUnknown(a.artist, 'Various artists'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(fontSize: 12.5),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ArtistsView extends ConsumerWidget {
  const _ArtistsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return _AsyncList<ArtistRow>(
      value: ref.watch(artistsProvider),
      empty: 'No artists yet.',
      builder: (artists) => Scrollbar(
        interactive: true,
        child: ListView.builder(
          key: const PageStorageKey('artists'),
          itemExtent: _twoLineExtent(context),
          itemCount: artists.length,
          padding: EdgeInsets.only(bottom: bottomInset(context)),
          itemBuilder: (context, i) {
            final a = artists[i];
            final name = orUnknown(a.name, 'Unknown artist');
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(fontSize: 15.5),
              ),
              subtitle: Text(
                '${plural(a.albumCount, 'album')} · ${plural(a.trackCount, 'song')}',
                style: text.bodyMedium?.copyWith(fontSize: 13),
              ),
              onTap: () => context.push(artistRoute(a.key, name)),
            );
          },
        ),
      ),
    );
  }
}

class _FoldersView extends ConsumerWidget {
  const _FoldersView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return _AsyncList<FolderRow>(
      value: ref.watch(foldersProvider),
      empty: 'No folders yet.',
      builder: (folders) => Scrollbar(
        interactive: true,
        child: ListView.builder(
          key: const PageStorageKey('folders'),
          itemExtent: _twoLineExtent(context),
          itemCount: folders.length,
          padding: EdgeInsets.only(bottom: bottomInset(context)),
          itemBuilder: (context, i) {
            final f = folders[i];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: Icon(Icons.folder_outlined, color: t.inkMuted),
              title: Text(
                folderName(f.path),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(fontSize: 15.5),
              ),
              subtitle: Text(
                '${f.path} · ${f.trackCount}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(fontSize: 12.5),
              ),
              onTap: () => context.push(folderRoute(f.path)),
            );
          },
        ),
      ),
    );
  }
}

class _GenresView extends ConsumerWidget {
  const _GenresView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final genres = ref.watch(genresProvider).value;
    if (genres == null) return const SizedBox.shrink();
    if (genres.isEmpty) {
      return const _Empty(
        message:
            'No genres yet.\nLong-press a song → Edit info to add genres or '
            'your own tags like "Gym".',
      );
    }
    final entries = genres.entries.toList();
    return ListView.builder(
      key: const PageStorageKey('genres'),
      itemExtent: _twoLineExtent(context),
      itemCount: entries.length,
      padding: EdgeInsets.only(bottom: bottomInset(context)),
      itemBuilder: (context, i) {
        final e = entries[i];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          leading: Icon(Icons.sell_outlined, color: t.accent),
          title: Text(
            e.key,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleMedium?.copyWith(fontSize: 15.5),
          ),
          subtitle: Text(
            plural(e.value.length, 'song'),
            style: text.bodyMedium?.copyWith(fontSize: 13),
          ),
          onTap: () => context.push(genreRoute(e.key)),
        );
      },
    );
  }
}

/// Two-line list row height that grows with the system font size.
double _twoLineExtent(BuildContext context) {
  final text = Theme.of(context).textTheme;
  final h =
      16 +
      textLinesHeight(context, [
        text.titleMedium?.copyWith(fontSize: 15.5),
        text.bodyMedium?.copyWith(fontSize: 13),
      ]);
  return h < 64 ? 64 : h;
}
