import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../app/providers.dart';
import '../../data/library/indexer.dart';
import '../../theme/presets.dart';
import 'greetings.dart';
import '../../platform/library_api.g.dart';
import '../../theme/tokens.dart';

final _minDurationProvider = FutureProvider<int>((ref) async {
  final v = await ref.watch(databaseProvider).getValue(kMinDurationKey);
  return int.tryParse(v ?? '') ?? 30000;
});

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _durations = [0, 15000, 30000, 60000, 120000];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final themeId = ref.watch(themeProvider);
    final excluded = ref.watch(excludedFoldersProvider).value ?? const [];
    final minMs = ref.watch(_minDurationProvider).value ?? 30000;
    final status = ref.watch(scanStatusProvider).value;

    Widget section(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
      child: Text(label.toUpperCase(), style: text.labelSmall),
    );

    final themes = <(String, String)>[
      (Presets.followSystemId, 'Match system (Light / Ink & Rose)'),
      for (final p in Presets.all) (p.id, p.name),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          section('Look'),
          RadioGroup<String>(
            groupValue: themeId,
            onChanged: (id) => ref.read(themeProvider.notifier).select(id!),
            child: Column(
              children: [
                for (final (id, name) in themes)
                  RadioListTile<String>(value: id, title: Text(name)),
              ],
            ),
          ),
          ListTile(
            leading: Icon(Icons.waving_hand_outlined, color: t.inkMuted),
            title: const Text('Home greetings'),
            subtitle: const Text(
              'Write your own for morning, afternoon, evening and night',
            ),
            onTap: () => editGreetings(context, ref),
          ),
          section('Library'),
          ListTile(
            title: const Text('Skip short files'),
            subtitle: Text(
              minMs == 0
                  ? 'Show everything'
                  : 'Hide audio shorter than ${minMs ~/ 1000} seconds '
                        '(voice notes, ringtones)',
            ),
            trailing: DropdownButton<int>(
              value: _durations.contains(minMs) ? minMs : 30000,
              underline: const SizedBox.shrink(),
              items: [
                for (final d in _durations)
                  DropdownMenuItem(
                    value: d,
                    child: Text(d == 0 ? 'Off' : '${d ~/ 1000} s'),
                  ),
              ],
              onChanged: (d) async {
                await ref
                    .read(databaseProvider)
                    .setValue(kMinDurationKey, '$d');
                ref.invalidate(_minDurationProvider);
                ref.read(indexerProvider).scan();
              },
            ),
          ),
          if (excluded.isEmpty)
            ListTile(
              title: const Text('Hidden folders'),
              subtitle: const Text(
                'None. Open a folder in the Folders tab and choose '
                '"Hide this folder" to hide it.',
              ),
            )
          else ...[
            const ListTile(title: Text('Hidden folders')),
            for (final f in excluded)
              ListTile(
                contentPadding: const EdgeInsets.only(left: 32, right: 8),
                leading: Icon(Icons.visibility_off_outlined, color: t.inkFaint),
                title: Text(f, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: TextButton(
                  onPressed: () async {
                    await ref.read(databaseProvider).removeExcludedFolder(f);
                    ref.read(indexerProvider).scan();
                  },
                  child: const Text('Show'),
                ),
              ),
          ],
          const _AddedFolders(),
          ListTile(
            title: const Text('Rescan library'),
            subtitle: Text(_statusText(status)),
            trailing: status?.running == true
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            onTap: () => ref.read(indexerProvider).scan(forceAll: true),
          ),
          section('Playback'),
          ListTile(
            leading: Icon(Icons.graphic_eq_rounded, color: t.inkMuted),
            title: const Text('Sound'),
            subtitle: const Text('Equalizer, 3D / 4D sound and crossfade'),
            onTap: () => context.push('/equalizer'),
          ),
          ListTile(
            leading: Icon(Icons.movie_filter_outlined, color: t.inkMuted),
            title: const Text('Extract audio from a video'),
            subtitle: const Text('Saved to Music/Spindle'),
            onTap: () => context.push('/extract'),
          ),
          ListTile(
            leading: Icon(Icons.battery_saver_outlined, color: t.inkMuted),
            title: const Text('Keep music playing in the background'),
            subtitle: const Text(
              'If music stops when the screen is off, your phone may be '
              'putting Spindle to sleep. Tap for the one-time fix.',
            ),
            onTap: () => _batteryHelp(context),
          ),
          section('About'),
          const ListTile(
            title: Text('Spindle'),
            subtitle: Text(
              'Free and open source (GPL-3.0). No ads, no tracking, no internet access.',
            ),
          ),
          ListTile(
            title: const Text('Open-source licences'),
            subtitle: const Text('Libraries and the Outfit font'),
            onTap: () =>
                showLicensePage(context: context, applicationName: 'Spindle'),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  static void _batteryHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Stop the phone from pausing Spindle'),
        content: const Text(
          'Samsung, Xiaomi and some other phones close background apps to save '
          'battery, which can cut your music off.\n\n'
          'Samsung: App info → Battery → choose "Unrestricted".\n'
          'Also check Settings → Battery → Background usage limits, and make sure '
          'Spindle is not under "Sleeping apps" or "Deep sleeping apps".\n\n'
          'Xiaomi: App info → Battery saver → "No restrictions", and enable '
          'Autostart.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Open app info'),
          ),
        ],
      ),
    );
  }

  static String _statusText(ScanStatus? s) {
    const idle = 'Spindle also rescans automatically when files change.';
    if (s == null) return idle;
    if (s.running) return 'Scanning…';
    if (s.error != null) return 'Last scan failed: ${s.error}';
    final d = s.lastDiff;
    if (d == null) return idle;
    return 'Last scan ${s.lastDurationMs} ms · '
        '${d.inserts.length} added, ${d.updates.length} updated, '
        '${d.markMissing.length + d.removeFiltered.length} removed';
  }
}

final _addedFoldersProvider = FutureProvider<List<FolderMsg>>(
  (ref) => ref.watch(documentsApiProvider).addedFolders(),
);

/// Folders added through the system folder picker, for music the phone's
/// media index misses (e.g. folders with a .nomedia file).
class _AddedFolders extends ConsumerWidget {
  const _AddedFolders();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final folders = ref.watch(_addedFoldersProvider).value ?? const [];
    final api = ref.read(documentsApiProvider);

    Future<void> changed() async {
      ref.invalidate(_addedFoldersProvider);
      await ref.read(indexerProvider).scan();
    }

    return Column(
      children: [
        ListTile(
          title: const Text('Add a music folder'),
          subtitle: const Text(
            "For songs that don't show up on their own, e.g. in folders "
            'other apps keep hidden.',
          ),
          trailing: const Icon(Icons.create_new_folder_outlined),
          onTap: () async {
            final added = await api.addFolder();
            if (added != null) await changed();
          },
        ),
        for (final f in folders)
          ListTile(
            contentPadding: const EdgeInsets.only(left: 32, right: 8),
            leading: Icon(Icons.folder_special_outlined, color: t.inkMuted),
            title: Text(f.label, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: TextButton(
              onPressed: () async {
                await api.removeFolder(f.uri);
                await changed();
              },
              child: const Text('Remove'),
            ),
          ),
      ],
    );
  }
}
