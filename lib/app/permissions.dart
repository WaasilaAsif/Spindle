import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../platform/library_api.g.dart';
import 'providers.dart';

enum LibraryAccess { unknown, granted, denied, permanentlyDenied }

/// Storage permission for reading audio. Android 13+ uses the narrow
/// READ_MEDIA_AUDIO ("Music and audio"); older versions READ_EXTERNAL_STORAGE.
class LibraryPermission extends Notifier<LibraryAccess> {
  @override
  LibraryAccess build() => ref.read(initialLibraryAccessProvider);

  Future<Permission> _permission() =>
      permissionFor(ref.read(libraryApiProvider));

  Future<void> refresh() async {
    state = await checkLibraryAccess(ref.read(libraryApiProvider));
  }

  Future<void> request() async {
    final p = await _permission();
    final status = await p.request();
    state = _map(status);
  }

  Future<void> openSettings() => openAppSettings();

  static LibraryAccess _map(PermissionStatus s) {
    if (s.isGranted || s.isLimited) return LibraryAccess.granted;
    if (s.isPermanentlyDenied) return LibraryAccess.permanentlyDenied;
    return LibraryAccess.denied;
  }
}

final libraryPermissionProvider =
    NotifierProvider<LibraryPermission, LibraryAccess>(LibraryPermission.new);

Future<Permission> permissionFor(LibraryHostApi api) async =>
    await api.sdkInt() >= 33 ? Permission.audio : Permission.storage;

/// Called in main() before runApp so the first frame already knows whether to
/// show the library or the permission screen (no blank → content pop).
Future<LibraryAccess> checkLibraryAccess(LibraryHostApi api) async =>
    LibraryPermission._map(await (await permissionFor(api)).status);

final initialLibraryAccessProvider = Provider<LibraryAccess>(
  (ref) => LibraryAccess.unknown,
);
