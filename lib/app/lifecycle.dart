import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/library_api.g.dart';
import '../player/player_providers.dart';
import 'permissions.dart';
import 'providers.dart';

/// Keeps the library fresh without ever blocking the UI:
/// - after the first frame (cached DB is already on screen),
/// - when MediaStore reports a change (debounced on the Kotlin side),
/// - when the app comes back to the foreground.
class LibraryLifecycle extends ConsumerStatefulWidget {
  const LibraryLifecycle({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<LibraryLifecycle> createState() => _LibraryLifecycleState();
}

class _LibraryLifecycleState extends ConsumerState<LibraryLifecycle>
    with WidgetsBindingObserver
    implements LibraryFlutterApi {
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LibraryFlutterApi.setUp(this);
    // Permission is resolved before runApp, so react to the initial value too.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _onAccess(ref.read(libraryPermissionProvider)),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    LibraryFlutterApi.setUp(null);
    super.dispose();
  }

  @override
  void onMediaStoreChanged() => _scan();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // The user may have granted/revoked access in Settings meanwhile.
      ref.read(libraryPermissionProvider.notifier).refresh();
      _scan();
    }
  }

  void _scan() {
    if (ref.read(libraryPermissionProvider) != LibraryAccess.granted) return;
    ref.read(indexerProvider).scan();
  }

  void _onAccess(LibraryAccess access) {
    final granted = access == LibraryAccess.granted;
    if (granted != _listening) {
      _listening = granted;
      ref.read(libraryApiProvider).setChangeListening(granted);
    }
    if (granted) {
      // Let the cached library paint first, then scan and bring the audio
      // service up (restoring the last queue, paused) in the background.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scan();
        ref.read(playerControllerProvider).restoreLastSession();
        ref.read(eqProvider); // re-apply the saved equalizer
        ref.read(soundProvider); // and crossfade / 3D / 4D
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryPermissionProvider, (_, next) => _onAccess(next));
    return widget.child;
  }
}
