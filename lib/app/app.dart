import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/presets.dart';
import '../ui/player/mini_player.dart';
import '../theme/theme_builder.dart';
import 'lifecycle.dart';
import 'providers.dart';
import 'router.dart';

class SpindleApp extends ConsumerWidget {
  const SpindleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(themeProvider);
    final followSystem = id == Presets.followSystemId;
    final light = followSystem ? Presets.minimalLight : Presets.byId(id);
    return LibraryLifecycle(
      child: MaterialApp.router(
        title: 'Spindle',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(light),
        darkTheme: buildTheme(followSystem ? Presets.minimalDark : light),
        themeMode: followSystem
            ? ThemeMode.system
            : (light.brightness == Brightness.dark
                  ? ThemeMode.dark
                  : ThemeMode.light),
        themeAnimationDuration: light.motionMedium,
        themeAnimationCurve: light.curve,
        routerConfig: appRouter,
        builder: (context, child) => PlayerShell(child: child!),
      ),
    );
  }
}
