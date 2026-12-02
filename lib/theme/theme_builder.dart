import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Turns design tokens into a Material [ThemeData], so stock widgets
/// (scrollbars, dialogs, switches) match the preset without per-widget styling.
ThemeData buildTheme(SpindleTokens t) {
  final scheme = ColorScheme(
    brightness: t.brightness,
    primary: t.accent,
    onPrimary: t.onAccent,
    secondary: t.accent,
    onSecondary: t.onAccent,
    error: const Color(0xFFD64545),
    onError: Colors.white,
    surface: t.background,
    onSurface: t.ink,
    onSurfaceVariant: t.inkMuted,
    surfaceContainerLowest: t.background,
    surfaceContainerLow: t.surface,
    surfaceContainer: t.surface,
    surfaceContainerHigh: t.surfaceRaised,
    surfaceContainerHighest: t.surfaceRaised,
    outline: t.inkFaint,
    outlineVariant: t.divider,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: t.brightness,
    fontFamily: t.fontFamily,
    scaffoldBackgroundColor: t.background,
    splashFactory: InkSparkle.splashFactory,
  );

  final text = base.textTheme.apply(bodyColor: t.ink, displayColor: t.ink);

  return base.copyWith(
    extensions: [t],
    textTheme: text.copyWith(
      headlineLarge: text.headlineLarge?.copyWith(
        fontFamily: t.displayFontFamily,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
        height: 1.05,
      ),
      titleMedium: text.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      bodyMedium: text.bodyMedium?.copyWith(color: t.inkMuted),
      labelSmall: text.labelSmall?.copyWith(
        color: t.inkFaint,
        letterSpacing: 0.6,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
    dividerTheme: DividerThemeData(color: t.divider, space: 1, thickness: 1),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(t.inkFaint.withValues(alpha: 0.6)),
      radius: Radius.circular(t.radiusSm),
      thickness: const WidgetStatePropertyAll(6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: t.surface,
      indicatorColor: t.accent.withValues(alpha: 0.18),
      elevation: 0,
      height: 72, // 64 overflowed with labels at large font sizes
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: t.background,
      foregroundColor: t.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      },
    ),
  );
}
