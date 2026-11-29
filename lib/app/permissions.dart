import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'providers.dart';

enum LibraryAccess { unknown, granted, denied, permanentlyDenied }

/// Storage permission for reading audio. Android 13+ uses the narrow
/// READ_MEDIA_AUDIO ("Music and audio"); older versions READ_EXTERNAL_STORAGE.
class LibraryPermission extends Notifier<LibraryAccess> {
  @override
  LibraryAccess build() {
    refresh();
    return LibraryAccess.unknown;
  }

  Future<Permission> _permission() async {
    final sdk = await ref.read(libraryApiProvider).sdkInt();
    return sdk >= 33 ? Permission.audio : Permission.storage;
  }

  Future<void> refresh() async {
    final status = await (await _permission()).status;
    state = _map(status);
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
