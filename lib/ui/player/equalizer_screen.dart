import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/player/equalizer.dart';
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
      appBar: AppBar(title: const Text('Equalizer')),
      body: ListView(
        padding: EdgeInsets.only(bottom: bottomInset(context)),
        children: [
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
