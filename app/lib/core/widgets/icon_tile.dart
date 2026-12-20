import 'package:material_ui/material_ui.dart';

import '../constants/sport_style.dart';
import '../theme/app_theme.dart';

/// An icon on its own tinted square.
///
/// A bare glyph in a list row is a grey smudge you learn to ignore. Give it a
/// square of its own colour and it becomes a landmark: you stop reading the
/// rows and start aiming at the one you want.
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    required this.tint,
    this.size = 34,
    this.solid = false,
  });

  final IconData icon;
  final Color tint;
  final double size;

  /// Fills the square with the tint and puts a dark glyph on it, for the one
  /// or two places that need to shout.
  final bool solid;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.3),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: solid
            ? [tint, Color.lerp(tint, Colors.black, 0.25)!]
            : [tint.withValues(alpha: 0.24), tint.withValues(alpha: 0.10)],
      ),
      border: Border.all(color: tint.withValues(alpha: solid ? 0.0 : 0.26)),
    ),
    child: Icon(
      icon,
      size: size * 0.55,
      color: solid ? AppColors.background : tint,
    ),
  );
}

/// The sport an athlete trains in, as its own icon and colour.
///
/// Comes in two shapes: a full chip for profiles, and a bare tile for list
/// rows where the sport is one of four things competing for the same strip
/// of space.
class SportChip extends StatelessWidget {
  const SportChip({
    super.key,
    required this.sport,
    this.compact = false,
    this.size = 30,
  });

  final String? sport;

  /// Icon only, no label.
  final bool compact;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = styleForSport(sport);
    final tile = IconTile(icon: style.icon, tint: style.tint, size: size);
    if (compact) {
      return Semantics(label: sport ?? 'Sport', child: tile);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        tile,
        const SizedBox(width: 9),
        Text(
          (sport ?? 'Sport').toUpperCase(),
          style: AppType.eyebrow(size: 10.5, color: style.tint),
        ),
      ],
    );
  }
}
