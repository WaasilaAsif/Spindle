import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/permissions.dart';
import '../../theme/tokens.dart';
import '../common/insets.dart';

/// Explains *why* before the system dialog appears (people grant far more
/// often when they know what it's for), and offers a way out if they said
/// "Don't allow" permanently.
class PermissionGate extends ConsumerWidget {
  const PermissionGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final access = ref.watch(libraryPermissionProvider);
    final notifier = ref.read(libraryPermissionProvider.notifier);
    final blocked = access == LibraryAccess.permanentlyDenied;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 32, 20, bottomInset(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.library_music_outlined, size: 40, color: t.accent),
          const SizedBox(height: 20),
          Text(
            'Let Spindle see your music',
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Text(
            'Spindle plays the audio files already on your phone. It reads '
            'them where they are — nothing is copied, uploaded or shared. '
            'The app has no internet access at all.',
            style: text.bodyLarge?.copyWith(color: t.inkMuted, height: 1.45),
          ),
          if (blocked) ...[
            const SizedBox(height: 12),
            Text(
              'Access was turned off. Open Settings → Permissions → '
              'Music and audio → Allow.',
              style: text.bodyMedium,
            ),
          ],
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: blocked ? notifier.openSettings : notifier.request,
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(t.radiusMd),
                ),
              ),
              child: Text(blocked ? 'Open settings' : 'Allow access to music'),
            ),
          ),
        ],
      ),
    );
  }
}
