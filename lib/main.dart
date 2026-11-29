import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/perf.dart';
import 'data/db/database.dart';

Future<void> main() async {
  Perf.mark('main');
  WidgetsFlutterBinding.ensureInitialized();

  // Open the DB before the first frame: it's needed for the cached library
  // anyway, and lets us apply the saved theme without a flash.
  final db = AppDatabase();
  final themeId = await db.getValue(kThemeKey);
  Perf.mark('db-ready');

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        initialThemeIdProvider.overrideWithValue(themeId),
      ],
      child: const SpindleApp(),
    ),
  );

  SchedulerBinding.instance.addPostFrameCallback(
    (_) => Perf.mark('first-frame'),
  );
}
