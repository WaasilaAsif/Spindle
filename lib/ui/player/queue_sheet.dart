import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../player/player_providers.dart';
import '../../theme/tokens.dart';
import '../common/format.dart';

void showQueueSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) =>
        const FractionallySizedBox(heightFactor: 0.8, child: _QueueSheet()),
  );
}

/// Up next: tap to jump, drag the handle to reorder, swipe to remove.
/// Shown in the stored order; with shuffle on, playback follows a shuffled
/// order, so reordering is disabled to avoid confusion.
class _QueueSheet extends ConsumerWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final queue = ref.watch(queueProvider).value ?? const [];
    final state = ref.watch(playbackStateProvider).value;
    final handler = ref.watch(audioHandlerProvider).value;
    final current = state?.queueIndex ?? -1;
    final shuffled = handler?.shuffleEnabled ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            shuffled ? 'Queue · shuffled' : 'Queue · ${queue.length}',
            style: text.titleMedium,
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: queue.length,
            // onReorderItem already adjusts the target index for the
            // removed item, unlike the deprecated onReorder.
            onReorderItem: (from, to) => handler?.moveQueueItem(from, to),
            itemBuilder: (context, i) {
              final m = queue[i];
              final isCurrent = i == current;
              return Dismissible(
                key: ValueKey('${m.id}#$i'),
                direction: isCurrent
                    ? DismissDirection.none
                    : DismissDirection.endToStart,
                background: Container(
                  color: t.accent.withValues(alpha: 0.15),
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  child: Icon(Icons.remove_circle_outline, color: t.accent),
                ),
                onDismissed: (_) => handler?.removeQueueItemAt(i),
                child: ListTile(
                  contentPadding: const EdgeInsets.only(left: 20, right: 8),
                  title: Text(
                    m.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent ? t.accent : t.ink,
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    '${m.artist ?? 'Unknown artist'} · '
                    '${formatDuration(m.duration?.inMilliseconds ?? 0)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => handler?.skipToQueueItem(i),
                  trailing: shuffled
                      ? null
                      : ReorderableDragStartListener(
                          index: i,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: t.inkFaint,
                            ),
                          ),
                        ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
