import 'package:material_ui/material_ui.dart';

import '../web/tw.dart';
import '../web/web_motion.dart' show PageSwitch;

/// The site's colours for the few things Material draws itself: the date and
/// time pickers, menus and buttons inside MindLab. Everything else is built
/// from `core/web`.
ThemeData appTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Tw.indigo500,
        brightness: Brightness.dark,
      ).copyWith(
        primary: Tw.indigo500,
        onPrimary: Colors.white,
        primaryContainer: Tw.indigo600,
        onPrimaryContainer: Colors.white,
        error: Tw.red500,
        surface: Tw.gray900,
        onSurface: Tw.gray200,
        onSurfaceVariant: Tw.gray400,
        surfaceContainerLowest: Tw.gray900,
        surfaceContainerLow: Tw.gray800,
        surfaceContainer: Tw.gray800,
        surfaceContainerHigh: Tw.gray800,
        surfaceContainerHighest: Tw.gray700,
        outline: Tw.gray600,
        outlineVariant: Tw.gray700,
      );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final corner = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );
  return base.copyWith(
    scaffoldBackgroundColor: Tw.gray900,
    textTheme: base.textTheme.apply(
      fontFamily: tx(14, Tw.gray200).fontFamily,
      bodyColor: Tw.gray200,
      displayColor: Colors.white,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PageSwitch(),
        TargetPlatform.iOS: PageSwitch(),
      },
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: Tw.indigo600,
        foregroundColor: Colors.white,
        shape: corner,
        textStyle: tx(16, Colors.white, weight: bold),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Tw.gray800,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Tw.gray700),
      ),
    ),
    dividerTheme: const DividerThemeData(color: Tw.gray700, thickness: 1),
  );
}
