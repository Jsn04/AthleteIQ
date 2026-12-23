import 'package:material_ui/material_ui.dart';

/// The app's two looks. Dark is close to black with cool greys, so the
/// scores are the brightest thing on a page. Light is white cards on a pale
/// grey page with deeper shades of the same colours, so text still reads.
class Look {
  const Look._({
    required this.brightness,
    required this.page,
    required this.card,
    required this.raised,
    required this.line,
    required this.edge,
    required this.faint,
    required this.muted,
    required this.soft,
    required this.strong,
    required this.ink,
    required this.shadow,
  });

  final Brightness brightness;

  /// Behind everything, a card on it, and a box inside a card.
  final Color page, card, raised;

  /// Hairlines, and the outline of something you can press.
  final Color line, edge;

  /// Text, from barely there to full strength.
  final Color faint, muted, soft, strong, ink;
  final Color shadow;

  static const dark = Look._(
    brightness: Brightness.dark,
    page: Color(0xFF0A0B10),
    card: Color(0xFF14161E),
    raised: Color(0xFF1D202B),
    line: Color(0xFF242835),
    edge: Color(0xFF363B4C),
    faint: Color(0xFF858C9F),
    muted: Color(0xFFA3A9BA),
    soft: Color(0xFFCBCFDB),
    strong: Color(0xFFE4E7EF),
    ink: Color(0xFFF7F8FC),
    shadow: Color(0x00000000),
  );

  static const light = Look._(
    brightness: Brightness.light,
    page: Color(0xFFF4F5F9),
    card: Color(0xFFFFFFFF),
    raised: Color(0xFFE9ECF3),
    line: Color(0xFFE5E8EF),
    edge: Color(0xFFCDD2DE),
    faint: Color(0xFF687083),
    muted: Color(0xFF545B6D),
    soft: Color(0xFF363C4B),
    strong: Color(0xFF1E2330),
    ink: Color(0xFF0E1119),
    shadow: Color(0x140E1430),
  );

  static Look _on = dark;
  static Look get on => _on;
  static bool get isDark => _on.brightness == Brightness.dark;

  /// Switches the look. The app rebuilds every page afterwards.
  static void use(Brightness b) => _on = b == Brightness.dark ? dark : light;
}

/// Colours by name. The greys and the 200 to 400 shades, which carry text,
/// follow the look; the 500s and 600s are fills and lines and stay the same.
abstract final class Tw {
  static Color get gray100 => Look.on.ink;
  static Color get gray200 => Look.on.strong;
  static Color get gray300 => Look.on.soft;
  static Color get gray400 => Look.on.muted;
  static Color get gray500 => Look.on.faint;
  static Color get gray600 => Look.on.edge;
  static Color get gray700 => Look.on.line;
  static Color get gray800 => Look.on.card;
  static Color get gray850 => Look.on.raised;
  static Color get gray900 => Look.on.page;
  static Color get ink => Look.on.ink;

  static Color get indigo200 => _pick(0xFFC7D2FE, 0xFF4338CA);
  static Color get indigo300 => _pick(0xFFA5B4FC, 0xFF4338CA);
  static Color get indigo400 => _pick(0xFF818CF8, 0xFF4F46E5);
  static const indigo500 = Color(0xFF6366F1);
  static const indigo600 = Color(0xFF4F46E5);
  static Color get purple300 => _pick(0xFFD8B4FE, 0xFF7E22CE);
  static Color get purple400 => _pick(0xFFC084FC, 0xFF9333EA);
  static const purple500 = Color(0xFFA855F7);
  static const purple600 = Color(0xFF9333EA);
  static Color get blue300 => _pick(0xFF93C5FD, 0xFF1D4ED8);
  static Color get blue400 => _pick(0xFF60A5FA, 0xFF2563EB);
  static const blue500 = Color(0xFF3B82F6);
  static const blue600 = Color(0xFF2563EB);
  static Color get emerald400 => _pick(0xFF34D399, 0xFF047857);
  static const emerald500 = Color(0xFF10B981);
  static const emerald600 = Color(0xFF059669);
  static Color get green300 => _pick(0xFF86EFAC, 0xFF15803D);
  static Color get green400 => _pick(0xFF4ADE80, 0xFF15803D);
  static const green500 = Color(0xFF22C55E);
  static const green600 = Color(0xFF16A34A);
  static Color get amber200 => _pick(0xFFFDE68A, 0xFF92400E);
  static Color get amber300 => _pick(0xFFFCD34D, 0xFF92400E);
  static Color get amber400 => _pick(0xFFFBBF24, 0xFFB45309);
  static const amber500 = Color(0xFFF59E0B);
  static Color get yellow400 => _pick(0xFFFACC15, 0xFFA16207);
  static const yellow500 = Color(0xFFEAB308);
  static Color get orange400 => _pick(0xFFFB923C, 0xFFC2410C);
  static const orange500 = Color(0xFFF97316);
  static Color get rose400 => _pick(0xFFFB7185, 0xFFE11D48);
  static const rose500 = Color(0xFFF43F5E);
  static const rose600 = Color(0xFFE11D48);
  static Color get red300 => _pick(0xFFFCA5A5, 0xFFB91C1C);
  static Color get red400 => _pick(0xFFF87171, 0xFFDC2626);
  static const red500 = Color(0xFFEF4444);
  static const red600 = Color(0xFFDC2626);
  static Color get teal400 => _pick(0xFF2DD4BF, 0xFF0F766E);
  static const teal500 = Color(0xFF14B8A6);
  static const teal600 = Color(0xFF0D9488);
  static const green700 = Color(0xFF15803D);
  static const sky500 = Color(0xFF0EA5E9);
  static const amber600 = Color(0xFFD97706);
  static Color get cyan400 => _pick(0xFF22D3EE, 0xFF0E7490);
  static const navy = Color(0xFF0B1020);

  static Color _pick(int dark, int light) => Color(Look.isDark ? dark : light);

  /// The colour for a risk word from the API, in the portal's own shades.
  static Color risk(String? level, {Color? none}) => switch (riskKey(level)) {
    'red' => rose400,
    'yellow' => amber400,
    'green' => emerald400,
    _ => none ?? emerald400,
  };

  static Color riskFill(String? level) => switch (riskKey(level)) {
    'red' => rose500,
    'yellow' => amber500,
    _ => emerald500,
  };

  /// The API has answered in both words and colours over the years.
  static String riskKey(String? level) => switch (level?.trim().toLowerCase()) {
    'red' || 'high' || 'severe' || 'critical' => 'red',
    'yellow' || 'amber' || 'orange' || 'moderate' || 'medium' => 'yellow',
    'green' || 'low' || 'minimal' => 'green',
    _ => 'unknown',
  };
}

const black = FontWeight.w900;
const bold = FontWeight.w700;
const semibold = FontWeight.w600;

/// Text in Inter, with the right line height for its size.
TextStyle tx(
  double size,
  Color colour, {
  FontWeight weight = FontWeight.w400,
  double tracking = 0,
  double? height,
  bool italic = false,
}) => TextStyle(
  fontFamily: 'Inter',
  fontFeatures: const [FontFeature.tabularFigures()],
  leadingDistribution: TextLeadingDistribution.even,
  fontSize: size,
  color: colour,
  fontWeight: weight,
  letterSpacing: tracking * size,
  height:
      height ??
      switch (size) {
        12 => 16 / 12,
        14 => 20 / 14,
        16 => 1.5,
        18 => 28 / 18,
        20 => 1.4,
        24 => 32 / 24,
        30 => 1.2,
        36 => 40 / 36,
        _ => 1.5,
      },
  fontStyle: italic ? FontStyle.italic : FontStyle.normal,
);

/// `tracking-widest`, `tracking-tight` and `leading-relaxed`.
const widest = 0.1;
const wider = 0.05;
const tight = -0.025;
const relaxed = 1.625;

/// Scores, times and headlines, in the brand's tall condensed face.
TextStyle score(double size, Color colour, {double tracking = .01}) =>
    TextStyle(
      fontFamily: 'Bebas',
      fontSize: size,
      color: colour,
      letterSpacing: size * tracking,
      height: 1,
      leadingDistribution: TextLeadingDistribution.even,
    );
