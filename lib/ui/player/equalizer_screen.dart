import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/player/equalizer.dart';
import '../../domain/player/sound.dart';
import '../../player/player_providers.dart';
import '../../theme/tokens.dart';
import '../common/insets.dart';

/// On/off, presets and one slider per band of the phone's equalizer.
class EqualizerScreen extends ConsumerWidget {
  const EqualizerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eq = ref.watch(eqProvider).value ?? const EqState();
    final handler = ref.watch(audioHandlerProvider).value;
    final text = Theme.of(context).textTheme;
    final t = context.tokens;
    void set(EqState s) => ref.read(eqProvider.notifier).set(s);

    return Scaffold(
      appBar: AppBar(title: const Text('Sound')),
      body: ListView(
        padding: EdgeInsets.only(bottom: bottomInset(context)),
        children: [
          const _Header('Equalizer'),
          SwitchListTile(
            title: const Text('Use equalizer'),
            subtitle: const Text('Applies to everything Spindle plays'),
            value: eq.enabled,
            onChanged: (v) => set(eq.copyWith(enabled: v)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in EqPreset.values)
                  if (p != EqPreset.custom || eq.preset == EqPreset.custom)
                    ChoiceChip(
                      label: Text(p.label),
                      selected: eq.preset == p,
                      onSelected: eq.enabled
                          ? (_) => set(eq.copyWith(preset: p))
                          : null,
                    ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (handler == null)
            const SizedBox.shrink()
          else
            // The bands come from the phone once a song has been loaded.
            FutureBuilder<AndroidEqualizerParameters>(
              future: handler.eqBands,
              builder: (context, snap) {
                final p = snap.data;
                if (p == null) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Play a song to adjust the bands.',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(color: t.inkMuted),
                    ),
                  );
                }
                final centers = [for (final b in p.bands) b.centerFrequency];
                final gains = eq.gains(centers, p.minDecibels, p.maxDecibels);
                return _Bands(
                  enabled: eq.enabled,
                  centers: centers,
                  gains: gains,
                  min: p.minDecibels,
                  max: p.maxDecibels,
                  // Moving any slider switches to Custom, starting from the
                  // preset's curve.
                  onChanged: (i, v) {
                    final next = [...gains]..[i] = v;
                    set(
                      eq.copyWith(preset: EqPreset.custom, customGains: next),
                    );
                  },
                );
              },
            ),
          const _Header('3D / 4D sound'),
          const _SpatialSection(),
          const _Header('Crossfade'),
          const _CrossfadeSection(),
        ],
      ),
    );
  }
}

class _Bands extends StatelessWidget {
  const _Bands({
    required this.enabled,
    required this.centers,
    required this.gains,
    required this.min,
    required this.max,
    required this.onChanged,
  });
  final bool enabled;
  final List<double> centers, gains;
  final double min, max;
  final void Function(int band, double db) onChanged;

  static String _hz(double hz) => hz >= 1000
      ? '${(hz / 1000).toStringAsFixed(hz >= 10000 ? 0 : 1)} kHz'
      : '${hz.round()} Hz';

  static String _db(double db) =>
      '${db > 0 ? '+' : ''}${db.toStringAsFixed(db % 1 == 0 ? 0 : 1)}';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = context.tokens;
    return SizedBox(
      height: 300,
      child: Row(
        children: [
          for (var i = 0; i < centers.length; i++)
            Expanded(
              child: Column(
                children: [
                  Text(_db(gains[i]), style: text.labelMedium),
                  Expanded(
                    // A horizontal Slider turned on its side.
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: Slider(
                        value: gains[i].clamp(min, max),
                        min: min,
                        max: max,
                        divisions: ((max - min) * 2).round(), // 0.5 dB steps
                        onChanged: enabled ? (v) => onChanged(i, v) : null,
                      ),
                    ),
                  ),
                  Text(
                    _hz(centers[i]),
                    style: text.labelSmall?.copyWith(color: t.inkMuted),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w800),
    ),
  );
}

/// Off / 3D / 4D, with surround strength and room for fine-tuning.
class _SpatialSection extends ConsumerWidget {
  const _SpatialSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(soundProvider).value ?? const SoundState();
    final handler = ref.watch(audioHandlerProvider).value;
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    void set(SoundState v) => ref.read(soundProvider.notifier).set(v);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            '3D widens the sound around your head. 4D adds a hall around '
            'you as well. Best with headphones.',
            style: text.bodyMedium?.copyWith(color: t.inkMuted),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<SpatialMode>(
            segments: [
              for (final m in SpatialMode.values)
                ButtonSegment(value: m, label: Text(m.label)),
            ],
            selected: {s.mode},
            onSelectionChanged: (v) => set(s.withMode(v.first)),
          ),
        ),
        if (s.mode != SpatialMode.off) ...[
          ListTile(
            title: const Text('Surround strength'),
            subtitle: Slider(
              value: s.surround.toDouble(),
              max: 1000,
              divisions: 20,
              label: '${(s.surround / 10).round()} %',
              onChanged: (v) => set(s.copyWith(surround: v.round())),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in Room.values)
                  ChoiceChip(
                    label: Text(r == Room.off ? 'No room' : r.label),
                    selected: s.room == r,
                    onSelected: (_) => set(s.copyWith(room: r)),
                  ),
              ],
            ),
          ),
        ],
        // Tell the truth when the phone doesn't offer an effect.
        if (handler != null)
          ValueListenableBuilder(
            valueListenable: handler.effectsSupport,
            builder: (context, sup, _) {
              final notes = [
                if (sup != null && !sup.surround)
                  "3D surround isn't active on this output. Try headphones.",
                if (sup != null && !sup.room)
                  "This phone doesn't offer room ambience.",
              ];
              if (notes.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  notes.join(' '),
                  style: text.bodySmall?.copyWith(color: t.inkMuted),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Off (gapless) or 1–12 s of overlap between songs.
class _CrossfadeSection extends ConsumerWidget {
  const _CrossfadeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(soundProvider).value ?? const SoundState();
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    void set(SoundState v) => ref.read(soundProvider.notifier).set(v);
    final on = s.crossfadeSec > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: const Text('Crossfade between songs'),
          subtitle: Text(
            on
                ? 'The next song fades in as this one fades out'
                : 'Off: songs follow each other with no gap (gapless)',
          ),
          value: on,
          onChanged: (v) => set(s.copyWith(crossfadeSec: v ? 6 : 0)),
        ),
        if (on)
          ListTile(
            title: Text('Overlap: ${s.crossfadeSec} s'),
            subtitle: Slider(
              value: s.crossfadeSec.toDouble(),
              min: 1,
              max: SoundState.maxCrossfade.toDouble(),
              divisions: SoundState.maxCrossfade - 1,
              label: '${s.crossfadeSec} s',
              onChanged: (v) => set(s.copyWith(crossfadeSec: v.round())),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Text(
            'Skipped when you repeat one song, and on very short tracks.',
            style: text.bodySmall?.copyWith(color: t.inkMuted),
          ),
        ),
      ],
    );
  }
}
