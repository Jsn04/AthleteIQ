import 'package:material_ui/material_ui.dart';

import 'kit.dart';
import 'live_motion.dart';

/// The dark, lit panel that opens a page, with the lanes of a track behind
/// it. It is dark in both looks, like a stadium at night, so whatever sits
/// on it uses white and the greys of the dark look.
class Stage extends StatelessWidget {
  const Stage({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.radius = 30,
    this.light = const Color(0xFF818CF8),
    this.centre = const Offset(.9, .2),
    this.lanes = 5,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  /// The runners' lights, and the glow in the corner.
  final Color light;
  final Offset centre;
  final int lanes;

  static const page = Color(0xFF0B0C16);
  static Color get muted => Look.dark.muted;
  static Color get faint => Look.dark.faint;
  static Color get track => const Color(0xFF2A2D44);

  /// A verdict's colour on the stage, whichever look the app is in.
  static Color risk(String? level) => switch (Tw.riskKey(level)) {
    'red' => const Color(0xFFFB7185),
    'yellow' => const Color(0xFFFBBF24),
    'green' => const Color(0xFF34D399),
    _ => const Color(0xFF818CF8),
  };

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D1F42), Color(0xFF12132A), page],
          stops: [0, .5, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(centre.dx * 2 - 1, centre.dy * 2 - 1),
            radius: 1.1,
            colors: [light.withValues(alpha: .2), light.withValues(alpha: 0)],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: TrackLanes(
                light: light,
                line: Colors.white.withValues(alpha: .07),
                centre: centre,
                lanes: lanes,
                glow: .55,
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    ),
  );
}
