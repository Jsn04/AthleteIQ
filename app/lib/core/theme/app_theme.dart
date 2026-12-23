import 'package:material_ui/material_ui.dart';

import '../ui/reveal.dart' show PageGlide;
import '../ui/tw.dart';

/// Our colours for the few things Material draws itself: the date and time
/// pickers, menus, and the buttons inside MindLab. Everything else is built
/// from `core/ui`.
ThemeData appTheme(Look look) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Tw.indigo500,
        brightness: look.brightness,
      ).copyWith(
        primary: Tw.indigo500,
        onPrimary: Colors.white,
        primaryContainer: Tw.indigo600,
        onPrimaryContainer: Colors.white,
        error: Tw.red500,
        surface: look.page,
        onSurface: look.strong,
        onSurfaceVariant: look.muted,
        surfaceContainerLowest: look.page,
        surfaceContainerLow: look.card,
        surfaceContainer: look.card,
        surfaceContainerHigh: look.card,
        surfaceContainerHighest: look.raised,
        outline: look.edge,
        outlineVariant: look.line,
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Inter',
  );
  return base.copyWith(
    scaffoldBackgroundColor: look.page,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textTheme: base.textTheme.apply(
      bodyColor: look.strong,
      displayColor: look.ink,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PageGlide(),
        TargetPlatform.iOS: PageGlide(),
      },
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: Tw.indigo600,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        textStyle: tx(16, Colors.white, weight: semibold),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: look.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    dividerTheme: DividerThemeData(color: look.line, thickness: 1),
  );
}
