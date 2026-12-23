import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cupertino_ui/cupertino_ui.dart';

/// One set of app colours. AthleteIQ is a dark product — the website is
/// near-black with an indigo accent — so [Palette.dark] is the identity and
/// [Palette.night] is the deeper shade used by the tab bar and sheets.
/// [AppColors] serves whichever palette is active.
class Palette {
  const Palette({
    required this.brightness,
    required this.primary,
    required this.primaryDark,
    required this.primaryDeep,
    required this.primarySoft,
    required this.onSoft,
    required this.accent,
    required this.accentSoft,
    required this.violet,
    required this.sky,
    required this.ink,
    required this.inkStrong,
    required this.onInk,
    required this.inkMuted,
    required this.inkFaint,
    required this.inkDisabled,
    required this.background,
    required this.grouped,
    required this.card,
    required this.field,
    required this.outline,
    required this.hairline,
    required this.stroke,
    required this.raised,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
  });

  final Brightness brightness;

  /// Indigo. The one colour that means "this is AthleteIQ".
  /// [primaryDeep] is the far end of the button gradient.
  final Color primary, primaryDark, primaryDeep, primarySoft;

  /// Text and icons on a soft (tinted) fill.
  final Color onSoft;
  final Color accent, accentSoft;

  /// The middle and far stops of the brand gradient. Charts use them as
  /// second and third series colours so a graph stays on-brand.
  final Color violet, sky;

  /// Main text.
  final Color ink;

  /// Headings and numerals, a step brighter than [ink].
  final Color inkStrong;

  /// Text on an [ink] fill.
  final Color onInk;
  final Color inkMuted, inkFaint, inkDisabled;
  final Color background, grouped, card, field;
  final Color outline, hairline, stroke;

  /// Hero blocks that sit above the page: the readiness card, the next
  /// session card.
  final Color raised;

  final Color success, successSoft, warning, warningSoft, danger, dangerSoft;

  // ---- The website's colours ---------------------------------------------
  // Taken from athleteiqhq.com: a gray-950 page, cards drawn as white at
  // 2–5% opacity with a hairline, indigo for anything you can act on, and
  // the four metric colours used by every chart.
  //
  //   page    #030712      card    white @ 3%      hairline  white @ 8%
  //   indigo  #6366F1 · #818CF8 · #4F46E5
  //   ready   #4ADE80      manage  #EAB308         hold      #EF4444

  static const dark = Palette(
    brightness: Brightness.dark,
    primary: Color(0xFF6366F1),
    primaryDark: Color(0xFF818CF8),
    primaryDeep: Color(0xFF4F46E5),
    primarySoft: Color(0xFF1B1D3A),
    onSoft: Color(0xFFC7CBF5),
    // Indigo-400, not cyan. Cyan is not on the website, and as the cue
    // colour on a session plan it read as a different product.
    accent: Color(0xFF818CF8),
    accentSoft: Color(0xFF1B1D3A),
    violet: Color(0xFFA78BFA),
    sky: Color(0xFF60A5FA),
    ink: Color(0xFFE5E7EB),
    inkStrong: Color(0xFFFFFFFF),
    onInk: Color(0xFF030712),
    inkMuted: Color(0xFF9CA3AF),
    inkFaint: Color(0xFF6B7280),
    inkDisabled: Color(0xFF4B5563),
    background: Color(0xFF030712),
    grouped: Color(0xFF000000),
    // Cards are white at 3% over the page, flattened to an opaque value so
    // a list of them does not cost a layer each.
    card: Color(0xFF0B0E19),
    field: Color(0xFF10131E),
    outline: Color(0xFF1E2430),
    hairline: Color(0xFF171B25),
    stroke: Color(0xFF374151),
    raised: Color(0xFF10131E),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF0D2A1A),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF2C2408),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFF2E1113),
  );

  /// The tab bar and anything that floats over the page: a shade deeper
  /// than the page, so the chrome reads as a separate layer.
  static const nav = Palette(
    brightness: Brightness.dark,
    primary: Color(0xFF6366F1),
    primaryDark: Color(0xFF818CF8),
    primaryDeep: Color(0xFF4F46E5),
    primarySoft: Color(0xFF6366F1),
    onSoft: Color(0xFFFFFFFF),
    accent: Color(0xFF818CF8),
    accentSoft: Color(0xFF1B1D3A),
    violet: Color(0xFFA78BFA),
    sky: Color(0xFF60A5FA),
    ink: Color(0xFFE5E7EB),
    inkStrong: Color(0xFFFFFFFF),
    onInk: Color(0xFFFFFFFF),
    inkMuted: Color(0xFF9CA3AF),
    inkFaint: Color(0xFF6B7280),
    inkDisabled: Color(0xFF4B5563),
    background: Color(0xFF070B14),
    grouped: Color(0xFF030712),
    card: Color(0xFF070B14),
    field: Color(0xFF10131E),
    outline: Color(0xFF1A2130),
    hairline: Color(0xFF171B25),
    stroke: Color(0xFF374151),
    raised: Color(0xFF0B0E19),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF0D2A1A),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF2C2408),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFF2E1113),
  );
}

/// One spacing scale. Every gap in the app is one of these; anything else
/// is a mistake that makes two screens look subtly unlike each other.
class AppSpace {
  AppSpace._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  /// The left and right margin of every screen.
  static const double screen = 20;
}

/// Corner radii, by the kind of thing being rounded.
class AppRadius {
  AppRadius._();

  static const double chip = 12;
  static const double input = 12;
  static const double button = 16;
  static const double card = 20;
  static const double sheet = 28;
}

/// The raw website scale, as compile-time constants.
///
/// [AppColors] is the normal way to reach a colour, but its getters read the
/// active palette and so are not `const`. Anything that has to sit in a const
/// list — a table of per-row tints, the breathing phases — names a value here
/// instead of writing a hex literal into a screen.
class Brand {
  Brand._();

  static const indigo = Color(0xFF6366F1); // indigo-500
  static const indigoLight = Color(0xFF818CF8); // indigo-400
  static const indigoDeep = Color(0xFF4F46E5); // indigo-600
  static const violet = Color(0xFFA78BFA); // violet-400
  static const sky = Color(0xFF60A5FA); // blue-400
  static const teal = Color(0xFF2DD4BF); // teal-400
  static const slate = Color(0xFF94A3B8); // slate-400
  static const green = Color(0xFF4ADE80); // green-400
  static const amber = Color(0xFFFBBF24); // amber-400
  static const red = Color(0xFFEF4444); // red-500
  static const white = Color(0xFFFFFFFF);

  // Cards and sheets are white over the page rather than a flat fill, so a
  // card sitting on the aurora keeps a hint of what is behind it.
  static const fill08 = Color(0x14FFFFFF);
  static const fill07 = Color(0x12FFFFFF);
  static const fill05 = Color(0x0DFFFFFF);
  static const fill03 = Color(0x08FFFFFF);
  static const fill02 = Color(0x05FFFFFF);

  static const shadowSoft = Color(0x5C000000);
  static const shadowDeep = Color(0x8C000000);
}

/// Brand colours for the active look. Screens read these rather than writing
/// hex values, so a palette change lands everywhere at once.
class AppColors {
  AppColors._();

  static Palette _p = Palette.dark;
  static Palette get palette => _p;
  static bool get isDark => _p.brightness == Brightness.dark;

  static void use(Brightness b) => _p = Palette.dark;

  /// The exact indigo of the website's logo and buttons.
  static const Color brandIndigo = Color(0xFF6366F1);

  static Color get primary => _p.primary;
  static Color get primaryDark => _p.primaryDark;
  static Color get primaryDeep => _p.primaryDeep;
  static Color get primarySoft => _p.primarySoft;
  static Color get onSoft => _p.onSoft;
  static Color get accent => _p.accent;
  static Color get accentSoft => _p.accentSoft;
  static Color get violet => _p.violet;
  static Color get sky => _p.sky;

  static Color get ink => _p.ink;
  static Color get inkStrong => _p.inkStrong;
  static Color get onInk => _p.onInk;
  static Color get inkMuted => _p.inkMuted;
  static Color get inkFaint => _p.inkFaint;
  static Color get inkDisabled => _p.inkDisabled;

  static Color get background => _p.background;
  static Color get grouped => _p.grouped;
  static Color get card => _p.card;
  static Color get field => _p.field;
  static Color get outline => _p.outline;
  static Color get hairline => _p.hairline;
  static Color get stroke => _p.stroke;
  static Color get raised => _p.raised;

  static Color get success => _p.success;
  static Color get successSoft => _p.successSoft;
  static Color get warning => _p.warning;
  static Color get warningSoft => _p.warningSoft;
  static Color get danger => _p.danger;
  static Color get dangerSoft => _p.dangerSoft;

  // ---- Gradients ---------------------------------------------------------
  // Two, and only two. The button gradient marks the one thing to press on a
  // screen; the brand gradient is for progress and highlights. Anything that
  // needs a third is better flat.

  /// Primary buttons: 135 degrees, indigo-500 into indigo-600.
  static LinearGradient get buttonGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [_p.primary, _p.primaryDeep],
  );

  /// Progress bars, highlighted words, chart strokes.
  static LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [_p.primary, _p.violet, _p.sky],
  );

  // ---- Data colours, shared by every chart in the app --------------------
  static const Color energy = Color(0xFF3B82F6);
  static const Color sleep = Color(0xFFA855F7);
  static const Color soreness = Color(0xFFEF4444);
  static const Color mood = Color(0xFFEAB308);

  /// How a readiness score reads at a glance. A missing score is not a low
  /// score, and never gets a colour that suggests one.
  static Color forScore(num? score) {
    if (score == null) return inkFaint;
    if (score >= 70) return success;
    if (score >= 45) return warning;
    return danger;
  }

  /// The API has sent this field as both a word and a colour over the
  /// years ('low'/'high' from the model, 'green'/'amber'/'red' from the
  /// rules engine). Missing the colour names left a healthy athlete with
  /// a grey "GREEN RISK" pill beside an amber readiness gauge.
  static Color forRisk(String? level) => switch (level?.trim().toLowerCase()) {
    'high' || 'red' || 'severe' || 'critical' => danger,
    'moderate' || 'medium' || 'amber' || 'orange' || 'yellow' => warning,
    'low' || 'green' || 'minimal' => success,
    _ => inkFaint,
  };

  /// What to call that level in front of a coach. Never the raw value:
  /// "GREEN RISK" is a database word, not something you say out loud.
  static String riskWord(String? level) =>
      switch (level?.trim().toLowerCase()) {
        'high' || 'red' || 'severe' || 'critical' => 'High risk',
        'moderate' || 'medium' || 'amber' || 'orange' || 'yellow' => 'Caution',
        'low' || 'green' || 'minimal' => 'Low risk',
        _ => 'No data',
      };
}

/// The two typefaces from the website: Bebas Neue for headings and big
/// numbers, DM Sans for everything that is read rather than glanced at.
class AppType {
  AppType._();

  static TextStyle display(
    double size, {
    Color? color,
    double? letterSpacing,
  }) => GoogleFonts.bebasNeue(
    fontSize: size,
    height: 1.02,
    letterSpacing: letterSpacing ?? size * 0.04,
    color: color ?? AppColors.ink,
  );

  /// Big numbers. Tabular figures so a counting animation does not make the
  /// layout jump as the digits change width.
  static TextStyle numeral(double size, {Color? color}) =>
      GoogleFonts.bebasNeue(
        fontSize: size,
        height: 0.92,
        letterSpacing: 0,
        color: color ?? AppColors.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// The small uppercase label above a heading or a card's title.
  static TextStyle eyebrow({Color? color, double size = 11}) =>
      GoogleFonts.dmSans(
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.3,
        color: color ?? AppColors.inkFaint,
      );

  static TextStyle body(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w400,
    double height = 1.45,
  }) => GoogleFonts.dmSans(
    fontSize: size,
    color: color ?? AppColors.inkMuted,
    fontWeight: weight,
    height: height,
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData dark() => forPalette(Palette.dark);

  static ThemeData forPalette(Palette p) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: p.primary,
          brightness: p.brightness,
        ).copyWith(
          primary: p.primary,
          onPrimary: Colors.white,
          primaryContainer: p.primarySoft,
          onPrimaryContainer: p.onSoft,
          secondary: p.accent,
          onSecondary: Colors.white,
          secondaryContainer: p.accentSoft,
          onSecondaryContainer: p.onSoft,
          tertiary: p.warning,
          error: p.danger,
          errorContainer: p.dangerSoft,
          onErrorContainer: p.danger,
          surface: p.background,
          onSurface: p.ink,
          onSurfaceVariant: p.inkMuted,
          surfaceContainerLowest: p.grouped,
          surfaceContainerLow: p.card,
          surfaceContainer: p.card,
          surfaceContainerHigh: p.field,
          surfaceContainerHighest: p.field,
          outline: p.stroke,
          outlineVariant: p.outline,
        );
    return _build(scheme, p);
  }

  static ThemeData _build(ColorScheme scheme, Palette p) {
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    // Apply the family by name rather than through
    // GoogleFonts.dmSansTextTheme: that helper returns Flutter's own
    // TextTheme, which is a different type from the one material_ui's
    // ThemeData takes.
    final text = base.textTheme.apply(
      fontFamily: GoogleFonts.dmSans().fontFamily,
      bodyColor: p.ink,
      displayColor: p.ink,
    );
    // SAP's control radius. One value for every button, so a screen with
    // a primary, a secondary and a text button reads as one set.
    final rounded12 = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return base.copyWith(
      scaffoldBackgroundColor: p.background,
      textTheme: text.copyWith(
        headlineMedium: AppType.display(30, color: p.ink),
        headlineSmall: AppType.display(24, color: p.ink),
        titleLarge: text.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: text.titleMedium?.copyWith(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleSmall: text.titleSmall?.copyWith(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: text.bodyLarge?.copyWith(fontSize: 15.5, height: 1.45),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
        bodySmall: text.bodySmall?.copyWith(
          fontSize: 12.5,
          height: 1.4,
          color: p.inkMuted,
        ),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      // The same slide-in from the right on both platforms, which is what
      // most premium apps do: the Android zoom-up made a pushed screen
      // feel like a different app rather than the next page of this one.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: p.background,
        foregroundColor: p.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: const Border(),
        titleTextStyle: AppType.display(22, color: p.ink),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.outline),
        ),
      ),
      // Solid, flat, unshadowed. The brand colour is rare on purpose: it
      // belongs to the one primary button and the focus ring, and that
      // scarcity is most of what separates a premium control set from a
      // page where everything glows.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: p.primary.withValues(alpha: 0.45),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: rounded12,
          textStyle: GoogleFonts.dmSans(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          foregroundColor: p.ink,
          backgroundColor: Colors.transparent,
          side: BorderSide(color: p.stroke),
          shape: rounded12,
          textStyle: GoogleFonts.dmSans(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primaryDark,
          textStyle: GoogleFonts.dmSans(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
        ),
      ),
      // Neutral, not brand: a floating action that is the same colour as
      // the primary button makes two things compete for the same job.
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.ink,
        foregroundColor: p.onInk,
        elevation: 3,
        highlightElevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        extendedTextStyle: GoogleFonts.dmSans(
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
      // Selected reads as inverted neutral rather than brand indigo, and
      // carries no check mark: the fill already says it is on.
      chipTheme: ChipThemeData(
        backgroundColor: p.card,
        selectedColor: p.ink,
        disabledColor: p.card,
        checkmarkColor: Colors.transparent,
        showCheckmark: false,
        side: BorderSide(color: p.stroke),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelPadding: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        labelStyle: GoogleFonts.dmSans(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: p.ink,
        ),
        secondaryLabelStyle: GoogleFonts.dmSans(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: p.onInk,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.ink : p.card,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.onInk : p.inkMuted,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: p.stroke)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          textStyle: WidgetStatePropertyAll(
            GoogleFonts.dmSans(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 66,
        // White at 10%, not a brand blob.
        indicatorColor: p.ink.withValues(alpha: 0.10),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => GoogleFonts.dmSans(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: s.contains(WidgetState.selected) ? p.ink : p.inkMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 23,
            color: s.contains(WidgetState.selected) ? p.ink : p.inkMuted,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.card,
        contentTextStyle: GoogleFonts.dmSans(fontSize: 14, color: p.ink),
        actionTextColor: p.primaryDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.outline),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.outline),
        ),
        titleTextStyle: GoogleFonts.dmSans(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: p.ink,
        ),
        contentTextStyle: GoogleFonts.dmSans(
          fontSize: 14.5,
          height: 1.45,
          color: p.inkMuted,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.field,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: TextStyle(color: p.inkFaint),
        labelStyle: TextStyle(color: p.inkMuted),
        // Filled, with no border at rest: the ring appears only while the
        // field is focused, so a form reads as a stack of surfaces rather
        // than a stack of outlines.
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.danger, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.danger, width: 1.6),
        ),
        floatingLabelStyle: TextStyle(
          color: p.primaryDark,
          fontWeight: FontWeight.w600,
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.ink,
        unselectedLabelColor: p.inkMuted,
        indicatorColor: p.primary,
        dividerColor: p.hairline,
        labelStyle: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : null,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : null,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primary : null,
        ),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.primary,
        inactiveTrackColor: p.outline,
        thumbColor: Colors.white,
        overlayColor: p.primary.withValues(alpha: 0.14),
        trackHeight: 5,
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: p.primary,
        textColor: Colors.white,
      ),
      // Every icon button carries one, so they need to be legible rather
      // than the default near-black on near-black.
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.field,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.stroke),
        ),
        textStyle: GoogleFonts.dmSans(fontSize: 12.5, color: p.ink),
        waitDuration: const Duration(milliseconds: 500),
      ),
      dividerTheme: DividerThemeData(color: p.hairline, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(iconColor: p.inkMuted),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primaryDark,
        linearTrackColor: p.outline,
        circularTrackColor: p.outline,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.field,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
