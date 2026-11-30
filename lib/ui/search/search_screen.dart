import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/db/collections.dart';
import '../../data/db/database.dart';
import '../../theme/tokens.dart';
import '../common/insets.dart';
import '../library/track_actions.dart';
import '../library/track_tile.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<Track> _results = const [];
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    // Short debounce: feels instant but doesn't query on every keystroke.
    _debounce = Timer(const Duration(milliseconds: 120), () async {
      final results = await ref.read(databaseProvider).searchTracks(q);
      if (mounted) {
        setState(() {
          _query = q;
          _results = results;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text('Search', style: text.headlineLarge),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Songs, artists, albums',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _controller.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _controller.clear();
                            _onChanged('');
                          },
                        ),
                  filled: true,
                  fillColor: t.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(t.radiusMd),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _query.trim().isEmpty
                  ? const SizedBox.shrink()
                  : _results.isEmpty
                  ? Center(
                      child: Text(
                        'Nothing matches "$_query"',
                        style: text.bodyMedium,
                      ),
                    )
                  : ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.only(bottom: bottomInset(context)),
                      itemExtent: t.rowHeight,
                      itemCount: _results.length,
                      itemBuilder: (context, i) => TrackTile(
                        track: _results[i],
                        onTap: () => playFrom(ref, _results, i),
                        onLongPress: () =>
                            showTrackActions(context, ref, _results[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
