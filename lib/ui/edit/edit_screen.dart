import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../app/providers.dart';
import '../../data/db/database.dart';
import '../../data/db/edits.dart';
import '../../domain/library/track_info.dart';
import '../../theme/tokens.dart';
import '../common/dialogs.dart';
import '../widgets/art_thumb.dart';

/// Edit what Spindle shows for one song, or for every song of an album.
/// Files are never modified — see Edits in data/db/edits.dart.
class EditScreen extends ConsumerStatefulWidget {
  const EditScreen({super.key, required this.trackIds});
  final List<String> trackIds;

  @override
  ConsumerState<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends ConsumerState<EditScreen> {
  final _title = TextEditingController();
  final _artist = TextEditingController();
  final _album = TextEditingController();
  final _albumArtist = TextEditingController();
  List<String> _genres = [];
  List<String> _knownGenres = [];
  String? _newCover;
  Track? _first;
  bool _loading = true;

  bool get _many => widget.trackIds.length > 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final rows = await db.tracksByIds(widget.trackIds);
    final known = await db.allGenres();
    if (!mounted || rows.isEmpty) return;
    final t = rows.first;
    // For an album, only prefill fields that are the same on every song.
    String common(String Function(Track) f) =>
        rows.every((r) => f(r) == f(t)) ? f(t) : '';
    setState(() {
      _first = t;
      _title.text = t.title;
      _artist.text = common((r) => r.artist);
      _album.text = common((r) => r.album);
      _albumArtist.text = common((r) => r.albumArtist);
      _genres = splitGenres(common((r) => r.genre));
      _knownGenres = known;
      _loading = false;
    });
  }

  @override
  void dispose() {
    for (final c in [_title, _artist, _album, _albumArtist]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickCover() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200, // plenty for a cover; keeps the copy small
      maxHeight: 1200,
      imageQuality: 90,
    );
    if (picked == null) return;
    // Copy into app storage: the picker's file is temporary.
    final dir = Directory(
      '${(await getApplicationSupportDirectory()).path}/covers',
    );
    await dir.create(recursive: true);
    final dest = '${dir.path}/${const Uuid().v4()}.jpg';
    await File(picked.path).copy(dest);
    setState(() => _newCover = dest);
  }

  Future<void> _save() async {
    final t = _first;
    if (t == null) return;
    // Only send fields the user actually changed, so untouched ones keep
    // following the file's tags.
    String? changed(TextEditingController c, String original) {
      final v = c.text.trim();
      if (_many && v.isEmpty) return null; // blank = "leave each song as is"
      return v == original ? null : v;
    }

    final genre = joinGenres(_genres);
    await ref
        .read(databaseProvider)
        .saveEdits(
          widget.trackIds,
          TrackEdit(
            title: _many ? null : changed(_title, t.title),
            artist: changed(_artist, _many ? '' : t.artist),
            album: changed(_album, _many ? '' : t.album),
            albumArtist: changed(_albumArtist, _many ? '' : t.albumArtist),
            genre: (genre == t.genre && !_many) || (_many && genre.isEmpty)
                ? null
                : genre,
            artPath: _newCover,
          ),
        );
    if (mounted) context.pop();
  }

  Future<void> _reset() async {
    final ok = await confirm(
      context,
      title: 'Reset to file tags?',
      body:
          'Your edits for ${_many ? 'these songs' : 'this song'} are removed '
          'and the tags from the file come back.',
      action: 'Reset',
    );
    if (!ok) return;
    await ref.read(databaseProvider).resetEdits(widget.trackIds);
    ref.read(indexerProvider).scan(); // re-reads just these files
    if (mounted) context.pop();
  }

  Future<void> _addGenre() async {
    final v = await promptText(
      context,
      title: 'Add genre or tag',
      action: 'Add',
      hint: 'e.g. Gym, Rainy day',
    );
    if (v == null) return;
    setState(() => _genres = splitGenres(joinGenres([..._genres, v])));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final first = _first;

    Widget field(TextEditingController c, String label, {String? hint}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextField(
            controller: c,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: label,
              hintText: hint,
              border: const OutlineInputBorder(),
            ),
          ),
        );

    final suggestions = _knownGenres
        .where((g) => !_genres.any((x) => x.toLowerCase() == g.toLowerCase()))
        .take(12)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _many ? 'Edit ${widget.trackIds.length} songs' : 'Edit info',
        ),
        actions: [
          TextButton(
            onPressed: _loading ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: _loading || first == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Row(
                  children: [
                    _newCover != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(t.radiusMd),
                            child: Image.file(
                              File(_newCover!),
                              width: 96,
                              height: 96,
                              fit: BoxFit.cover,
                            ),
                          )
                        : ArtThumb(
                            trackUri: first.uri,
                            albumSourceId: first.albumSourceId,
                            overridePath: first.artOverride,
                            size: 96,
                            label: first.album.isEmpty
                                ? first.title
                                : first.album,
                            radius: t.radiusMd,
                          ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickCover,
                        icon: const Icon(Icons.image_outlined),
                        label: const Text('Change cover'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (!_many) field(_title, 'Title'),
                field(
                  _artist,
                  'Artist',
                  hint: _many ? 'Leave blank to keep each' : null,
                ),
                field(
                  _album,
                  'Album',
                  hint: _many ? 'Leave blank to keep each' : null,
                ),
                field(
                  _albumArtist,
                  'Album artist',
                  hint: 'Groups the album under one artist',
                ),
                Text('Genres & tags', style: text.titleSmall),
                const SizedBox(height: 4),
                Text(
                  'Use genres as your own tags, e.g. "Gym" or "Rainy day". '
                  'Browse them in Library → Genres.',
                  style: text.bodySmall?.copyWith(color: t.inkMuted),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final g in _genres)
                      InputChip(
                        label: Text(g),
                        onDeleted: () => setState(() => _genres.remove(g)),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add'),
                      onPressed: _addGenre,
                    ),
                  ],
                ),
                if (suggestions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final g in suggestions)
                        FilterChip(
                          label: Text(g),
                          selected: false,
                          onSelected: (_) => setState(() => _genres.add(g)),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 32),
                Text(
                  'Edits stay inside Spindle — your music files are not changed.',
                  style: text.bodySmall?.copyWith(color: t.inkFaint),
                ),
                TextButton(
                  onPressed: _reset,
                  child: const Text('Reset to file tags'),
                ),
              ],
            ),
    );
  }
}
