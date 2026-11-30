import 'package:material_ui/material_ui.dart';

import '../../data/db/database.dart';
import '../../theme/tokens.dart';
import '../common/format.dart';
import '../widgets/art_thumb.dart';

/// One song row. Fixed height (tokens.rowHeight) so lists can use
/// `itemExtent`, which lets Flutter skip measuring off-screen rows — the
/// single biggest win for smooth scrolling through thousands of tracks.
class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    this.onTap,
    this.onLongPress,
    this.showArt = true,
    this.leadingNumber,
  });

  final Track track;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showArt;
  final int? leadingNumber;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final artist = orUnknown(track.artist, 'Unknown artist');
    final subtitle = track.album.isEmpty ? artist : '$artist · ${track.album}';
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            if (showArt)
              ArtThumb(
                trackUri: track.uri,
                albumSourceId: track.albumSourceId,
                overridePath: track.artOverride,
                size: t.rowHeight - 18,
                label: track.album.isEmpty ? track.title : track.album,
              )
            else
              SizedBox(
                width: 28,
                child: Text(
                  leadingNumber?.toString() ?? '',
                  style: text.labelSmall,
                ),
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(fontSize: 15.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(formatDuration(track.durationMs), style: text.labelSmall),
          ],
        ),
      ),
    );
  }
}
