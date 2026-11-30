import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/db/collections.dart';
import '../../domain/stats/rewind.dart';
import '../../theme/tokens.dart';
import '../common/insets.dart';
import '../widgets/art_thumb.dart';
import 'rewind_copy.dart';

enum RewindPeriod {
  month('This month'),
  year('This year'),
  all('All time');

  const RewindPeriod(this.label);
  final String label;

  int get sinceMs {
    final now = DateTime.now();
    return switch (this) {
      RewindPeriod.month => DateTime(
        now.year,
        now.month,
      ).millisecondsSinceEpoch,
      RewindPeriod.year => DateTime(now.year).millisecondsSinceEpoch,
      RewindPeriod.all => 0,
    };
  }
}

final rewindProvider = StreamProvider.family<RewindStats, RewindPeriod>(
  (ref, period) => ref
      .watch(databaseProvider)
      .watchListenEvents(period.sinceMs)
      .map(computeRewind),
);

class RewindScreen extends ConsumerStatefulWidget {
  const RewindScreen({super.key});

  @override
  ConsumerState<RewindScreen> createState() => _RewindScreenState();
}

class _RewindScreenState extends ConsumerState<RewindScreen> {
  RewindPeriod _period = RewindPeriod.year;

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(rewindProvider(_period)).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Rewind')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, bottomInset(context)),
        children: [
          SegmentedButton<RewindPeriod>(
            segments: [
              for (final p in RewindPeriod.values)
                ButtonSegment(value: p, label: Text(p.label)),
            ],
            selected: {_period},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _period = s.first),
          ),
          const SizedBox(height: 16),
          if (stats == null)
            const SizedBox.shrink()
          else if (stats.isEmpty)
            _Card(child: _Line(RewindCopy.pick(RewindCopy.empty, {})))
          else
            ..._sections(context, stats),
        ],
      ),
    );
  }

  List<Widget> _sections(BuildContext context, RewindStats s) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final hours = (s.totalListenedMs / 3600000).toStringAsFixed(1);
    final top = s.topSongs.isEmpty ? null : s.topSongs.first;

    return [
      // Hero: total minutes, set big.
      _Card(
        color: t.accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${s.minutes}',
              style: text.displayLarge?.copyWith(
                color: t.onAccent,
                fontWeight: FontWeight.w800,
                letterSpacing: -2,
                height: 1,
              ),
            ),
            Text(
              'minutes listened',
              style: text.titleMedium?.copyWith(color: t.onAccent),
            ),
            const SizedBox(height: 12),
            Text(
              RewindCopy.pick(RewindCopy.minutes, {
                'minutes': s.minutes,
                'hours': hours,
              }),
              style: text.bodyLarge?.copyWith(
                color: t.onAccent.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
      Row(
        children: [
          Expanded(child: _Stat('${s.distinctSongs}', 'songs')),
          const SizedBox(width: 10),
          Expanded(child: _Stat('${s.plays}', 'plays')),
          const SizedBox(width: 10),
          Expanded(child: _Stat('${s.longestStreakDays}', 'day streak')),
        ],
      ),
      if (top != null)
        _Card(
          child: Row(
            children: [
              ArtThumb(
                trackUri: top.item.uri,
                albumSourceId: top.item.albumSourceId,
                size: 88,
                label: top.item.album.isEmpty ? top.item.title : top.item.album,
                radius: t.radiusMd,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Kicker('TOP SONG'),
                    Text(
                      top.item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _Line(
                      RewindCopy.pick(RewindCopy.topSong, {
                        'title': top.item.title,
                        'plays': top.plays,
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      if (s.topArtists.isNotEmpty)
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Kicker('TOP ARTISTS'),
              _Line(
                RewindCopy.pick(RewindCopy.topArtist, {
                  'artist': s.topArtists.first.item,
                }),
              ),
              const SizedBox(height: 12),
              _Bars(
                items: [
                  for (final a in s.topArtists)
                    (
                      a.item,
                      a.listenedMs,
                      '${formatMinutes(a.listenedMs)} min',
                    ),
                ],
              ),
            ],
          ),
        ),
      if (s.topGenres.isNotEmpty)
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Kicker('TOP GENRES'),
              _Line(
                RewindCopy.pick(RewindCopy.topGenre, {
                  'genre': s.topGenres.first.item,
                }),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, g) in s.topGenres.indexed)
                    Chip(
                      label: Text(g.item),
                      backgroundColor: t.accent.withValues(
                        alpha: 0.28 - i * 0.04,
                      ),
                      side: BorderSide.none,
                    ),
                ],
              ),
            ],
          ),
        ),
      _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Kicker('YOUR LISTENING CLOCK'),
            _Line(
              RewindCopy.pick(switch (s.persona) {
                Persona.nightOwl => RewindCopy.nightOwl,
                Persona.earlyBird => RewindCopy.earlyBird,
                Persona.daytime => RewindCopy.daytime,
              }, {}),
            ),
            const SizedBox(height: 16),
            _Clock(hourly: s.hourly),
          ],
        ),
      ),
      _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Kicker('ODDS & ENDS'),
            _Line(
              RewindCopy.pick(RewindCopy.variety, {'songs': s.distinctSongs}),
            ),
            if (s.longestStreakDays > 1) ...[
              const SizedBox(height: 8),
              _Line(
                RewindCopy.pick(RewindCopy.streak, {
                  'days': s.longestStreakDays,
                }),
              ),
            ],
            if (s.firstSong != null) ...[
              const SizedBox(height: 8),
              _Line('Where it started: "${s.firstSong!.title}".'),
            ],
          ],
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Rewind is computed on your phone. Nothing leaves it.',
        textAlign: TextAlign.center,
        style: text.bodySmall?.copyWith(color: t.inkFaint),
      ),
    ];
  }
}

String formatMinutes(int ms) => '${(ms / 60000).round()}';

class _Card extends StatelessWidget {
  const _Card({required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color ?? t.surface,
        borderRadius: BorderRadius.circular(t.radiusLg),
      ),
      child: child,
    );
  }
}

class _Kicker extends StatelessWidget {
  const _Kicker(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: context.tokens.accent,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodyLarge);
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(t.radiusMd),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text(label, style: text.labelSmall),
        ],
      ),
    );
  }
}

/// Horizontal bars, longest = full width. Animates in.
class _Bars extends StatelessWidget {
  const _Bars({required this.items});
  final List<(String, int, String)> items;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final max = items.map((e) => e.$2).fold(1, (a, b) => a > b ? a : b);
    return Column(
      children: [
        for (final (i, (name, value, label)) in items.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${i + 1}  ',
                      style: TextStyle(
                        color: t.inkFaint,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(label, style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
                const SizedBox(height: 4),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: value / max),
                  duration: t.motionSlow * 2,
                  curve: t.curve,
                  builder: (_, v, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      backgroundColor: t.divider,
                      color: t.accent.withValues(alpha: 1 - i * 0.12),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 24 little columns, one per hour of the day.
class _Clock extends StatelessWidget {
  const _Clock({required this.hourly});
  final List<int> hourly;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final max = hourly.fold(1, (a, b) => a > b ? a : b);
    return Column(
      children: [
        SizedBox(
          height: 80,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final ms in hourly)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: ms / max),
                      duration: t.motionSlow * 2,
                      curve: t.curve,
                      builder: (_, v, _) => Container(
                        height: 4 + 76 * v,
                        decoration: BoxDecoration(
                          color: ms == 0 ? t.divider : t.accent,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final l in ['12am', '6am', '12pm', '6pm', '11pm'])
              Text(l, style: text.labelSmall),
          ],
        ),
      ],
    );
  }
}
