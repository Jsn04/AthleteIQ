import 'package:material_ui/material_ui.dart';

/// The icon and tint that stand for a sport.
///
/// A roster is a wall of names, and "SKATING" set in grey capitals under each
/// one does nothing to break it up. An icon in its own colour does: a coach
/// scanning a mixed academy finds their swimmers without reading a word.
class SportStyle {
  const SportStyle(this.icon, this.tint);

  final IconData icon;

  /// Cool hues only. Green, amber and red are spoken for — they mean ready,
  /// manage and hold back — and a sport that happens to be red would read as
  /// an athlete in trouble.
  final Color tint;
}

const _indigo = Color(0xFF818CF8);
const _violet = Color(0xFFA78BFA);
const _cyan = Color(0xFF22D3EE);
const _sky = Color(0xFF38BDF8);
const _teal = Color(0xFF2DD4BF);
const _blue = Color(0xFF60A5FA);
const _fuchsia = Color(0xFFE879F9);
const _slate = Color(0xFF94A3B8);
const _periwinkle = Color(0xFF9BA8F5);

/// Falls back to a generic mark, so a sport typed into the website that this
/// list has never heard of still gets a tile rather than a hole.
SportStyle styleForSport(String? sport) => switch ((sport ?? '')
    .trim()
    .toLowerCase()) {
  'athletics' => const SportStyle(Icons.directions_run_rounded, _cyan),
  'badminton' => const SportStyle(Icons.sports_tennis_rounded, _teal),
  'basketball' => const SportStyle(Icons.sports_basketball_rounded, _sky),
  'boxing' => const SportStyle(Icons.sports_mma_rounded, _fuchsia),
  'cricket' => const SportStyle(Icons.sports_cricket_rounded, _blue),
  'cycling' => const SportStyle(Icons.directions_bike_rounded, _teal),
  'football' => const SportStyle(Icons.sports_soccer_rounded, _indigo),
  'gymnastics' => const SportStyle(Icons.sports_gymnastics_rounded, _violet),
  'hockey' => const SportStyle(Icons.sports_hockey_rounded, _sky),
  'judo' => const SportStyle(Icons.sports_martial_arts_rounded, _fuchsia),
  'kabaddi' => const SportStyle(Icons.sports_kabaddi_rounded, _periwinkle),
  'karate' => const SportStyle(Icons.sports_martial_arts_rounded, _violet),
  'rowing' => const SportStyle(Icons.rowing_rounded, _cyan),
  'shooting' => const SportStyle(Icons.my_location_rounded, _slate),
  'skating' => const SportStyle(Icons.roller_skating_rounded, _violet),
  'swimming' => const SportStyle(Icons.pool_rounded, _cyan),
  'table tennis' => const SportStyle(Icons.sports_tennis_rounded, _blue),
  'taekwondo' => const SportStyle(Icons.sports_martial_arts_rounded, _sky),
  'tennis' => const SportStyle(Icons.sports_tennis_rounded, _teal),
  'volleyball' => const SportStyle(Icons.sports_volleyball_rounded, _indigo),
  'weightlifting' => const SportStyle(Icons.fitness_center_rounded, _slate),
  'wrestling' => const SportStyle(Icons.sports_kabaddi_rounded, _fuchsia),
  // Gym academies have members rather than a sport.
  'gym' || 'fitness' => const SportStyle(Icons.fitness_center_rounded, _indigo),
  _ => const SportStyle(Icons.sports_rounded, _periwinkle),
};
