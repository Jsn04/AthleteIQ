import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// The website's colours and type scale, under the names the website uses.
///
/// The app mirrors athleteiqhq.com screen for screen, and the site is written
/// in Tailwind. Keeping its names here means a change over there can be
/// carried across by reading one line against the other.
abstract final class Tw {
  static const gray100 = Color(0xFFF3F4F6);
  static const gray200 = Color(0xFFE5E7EB);
  static const gray300 = Color(0xFFD1D5DB);
  static const gray400 = Color(0xFF9CA3AF);
  static const gray500 = Color(0xFF6B7280);
  static const gray600 = Color(0xFF4B5563);
  static const gray700 = Color(0xFF374151);
  static const gray800 = Color(0xFF1F2937);
  static const gray900 = Color(0xFF111827);
  static const gray950 = Color(0xFF030712);

  static const indigo200 = Color(0xFFC7D2FE);
  static const indigo300 = Color(0xFFA5B4FC);
  static const indigo400 = Color(0xFF818CF8);
  static const indigo500 = Color(0xFF6366F1);
  static const indigo600 = Color(0xFF4F46E5);
  static const purple300 = Color(0xFFD8B4FE);
  static const purple400 = Color(0xFFC084FC);
  static const purple500 = Color(0xFFA855F7);
  static const purple600 = Color(0xFF9333EA);
  static const blue300 = Color(0xFF93C5FD);
  static const blue400 = Color(0xFF60A5FA);
  static const blue500 = Color(0xFF3B82F6);
  static const blue600 = Color(0xFF2563EB);
  static const emerald400 = Color(0xFF34D399);
  static const emerald500 = Color(0xFF10B981);
  static const emerald600 = Color(0xFF059669);
  static const green300 = Color(0xFF86EFAC);
  static const green400 = Color(0xFF4ADE80);
  static const green500 = Color(0xFF22C55E);
  static const green600 = Color(0xFF16A34A);
  static const amber200 = Color(0xFFFDE68A);
  static const amber300 = Color(0xFFFCD34D);
  static const amber400 = Color(0xFFFBBF24);
  static const amber500 = Color(0xFFF59E0B);
  static const yellow400 = Color(0xFFFACC15);
  static const yellow500 = Color(0xFFEAB308);
  static const orange400 = Color(0xFFFB923C);
  static const orange500 = Color(0xFFF97316);
  static const rose400 = Color(0xFFFB7185);
  static const rose500 = Color(0xFFF43F5E);
  static const rose600 = Color(0xFFE11D48);
  static const red300 = Color(0xFFFCA5A5);
  static const red400 = Color(0xFFF87171);
  static const red500 = Color(0xFFEF4444);
  static const red600 = Color(0xFFDC2626);
  static const teal400 = Color(0xFF2DD4BF);
  static const teal500 = Color(0xFF14B8A6);
  static const teal600 = Color(0xFF0D9488);
  static const green700 = Color(0xFF15803D);
  static const sky500 = Color(0xFF0EA5E9);
  static const amber600 = Color(0xFFD97706);
  static const cyan400 = Color(0xFF22D3EE);
  static const navy = Color(0xFF0B1020);

  /// The colour for a risk word from the API, in the portal's own shades.
  static Color risk(String? level, {Color none = emerald400}) =>
      switch (riskKey(level)) {
        'red' => rose400,
        'yellow' => amber400,
        'green' => emerald400,
        _ => none,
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

/// Text at a Tailwind size, with Tailwind's line height for that size.
TextStyle tx(
  double size,
  Color colour, {
  FontWeight weight = FontWeight.w400,
  double tracking = 0,
  double? height,
  bool italic = false,
}) => GoogleFonts.inter(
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
).copyWith(leadingDistribution: TextLeadingDistribution.even);

/// `tracking-widest`, `tracking-tight` and `leading-relaxed`.
const widest = 0.1;
const wider = 0.05;
const tight = -0.025;
const relaxed = 1.625;
