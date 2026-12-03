import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';

/// Parts of the day the Home greeting changes with.
enum DayPart {
  lateNight('Late night', 'Midnight – 5 am'),
  morning('Good morning', '5 am – noon'),
  afternoon('Good afternoon', 'Noon – 5 pm'),
  evening('Good evening', '5 pm – midnight');

  const DayPart(this.defaultText, this.hours);
  final String defaultText;
  final String hours;

  static DayPart at(DateTime now) => switch (now.hour) {
    < 5 => lateNight,
    < 12 => morning,
    < 17 => afternoon,
    _ => evening,
  };
}

const _key = 'ui.greetings';

/// The user's own greetings (blank = default), stored as JSON.
final greetingsProvider = FutureProvider<Map<DayPart, String>>((ref) async {
  final raw = await ref.read(databaseProvider).getValue(_key);
  if (raw == null) return const {};
  try {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return {
      for (final p in DayPart.values)
        if ((m[p.name] as String?)?.trim().isNotEmpty ?? false)
          p: (m[p.name] as String).trim(),
    };
  } catch (_) {
    return const {};
  }
});

/// The greeting to show right now.
String greetingFor(Map<DayPart, String> custom, DateTime now) {
  final part = DayPart.at(now);
  return custom[part] ?? part.defaultText;
}

/// Edit all four greetings at once.
Future<void> editGreetings(BuildContext context, WidgetRef ref) async {
  final current = await ref.read(greetingsProvider.future);
  if (!context.mounted) return;
  final result = await showDialog<Map<DayPart, String>>(
    context: context,
    builder: (_) => _GreetingsDialog(current: current),
  );
  if (result == null) return;
  await ref
      .read(databaseProvider)
      .setValue(
        _key,
        jsonEncode({for (final e in result.entries) e.key.name: e.value}),
      );
  ref.invalidate(greetingsProvider);
}

class _GreetingsDialog extends StatefulWidget {
  const _GreetingsDialog({required this.current});
  final Map<DayPart, String> current;

  @override
  State<_GreetingsDialog> createState() => _GreetingsDialogState();
}

class _GreetingsDialogState extends State<_GreetingsDialog> {
  // Disposed with the dialog's State, after the closing animation.
  late final _fields = {
    for (final p in DayPart.values)
      p: TextEditingController(text: widget.current[p] ?? ''),
  };

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Home greetings'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in DayPart.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: _fields[p],
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: p.hours,
                  hintText: p.defaultText,
                  helperText: 'Leave blank for "${p.defaultText}"',
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, <DayPart, String>{}),
          child: const Text('Reset all'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            for (final e in _fields.entries)
              if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
          }),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
