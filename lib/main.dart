import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/permissions.dart';
import 'app/providers.dart';
import 'core/perf.dart';
import 'data/db/database.dart';
import 'platform/library_api.g.dart';

Future<void> main() async {
  Perf.mark('main');
  WidgetsFlutterBinding.ensureInitialized();
  // Shown on the licences page; the file is read only when that page opens.
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL-Outfit.txt');
    yield LicenseEntryWithLineBreaks(const ['Outfit font'], text);
  });

  // Open the DB before the first frame: it's needed for the cached library
  // anyway, and lets us apply the saved theme without a flash.
  final db = AppDatabase();
  final (themeId, access) = await (
    db.getValue(kThemeKey),
    checkLibraryAccess(LibraryHostApi()),
  ).wait;
  Perf.mark('db-ready');

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialThemeIdProvider.overrideWithValue(themeId),
        initialLibraryAccessProvider.overrideWithValue(access),
      ],
      child: const SpindleApp(),
    ),
  );

  SchedulerBinding.instance.addPostFrameCallback(
    (_) => Perf.mark('first-frame'),
  );
}
