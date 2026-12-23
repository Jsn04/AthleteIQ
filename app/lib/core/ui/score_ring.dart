import 'package:material_ui/material_ui.dart';

import 'kit.dart';

/// An athlete's readiness as a ring that travels: tap a card and its small
/// ring grows into the large one on the page behind it, and back again.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.name,
    required this.value,
    required this.colour,
    required this.size,
    required this.stroke,
    required this.figure,
    required this.ink,
    this.track,
    this.still = false,
  });

  final String name;
  final num? value;
  final Color colour;
  final double size;
  final double stroke;

  /// The number's size and colour.
  final double figure;
  final Color ink;
  final Color? track;

  /// Already full, because it has just flown in.
  final bool still;

  /// Whose card was opened last. Only that card's ring may fly: the same
  /// person can be on a page twice, and two rings cannot share a flight.
  static final opened = ValueNotifier<Object?>(null);

  @override
  Widget build(BuildContext context) => Hero(
    tag: 'score $name',
    flightShuttleBuilder: (_, flight, _, _, _) => Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: flight,
        builder: (_, _) => LayoutBuilder(
          builder: (_, box) {
            final side = box.biggest.shortestSide;
            return Center(
              child: Dial(
                value: value,
                colour: colour,
                size: side,
                stroke: side * .088,
                track: Color.lerp(Tw.gray700, track, flight.value),
                still: true,
                child: Text(
                  '${value ?? '–'}',
                  textScaler: TextScaler.noScaling,
                  style: score(
                    side * .38,
                    Color.lerp(Tw.ink, Colors.white, flight.value)!,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Dial(
        value: value,
        colour: colour,
        size: size,
        stroke: stroke,
        track: track,
        still: still,
        child: still
            ? Text('${value ?? '–'}', style: score(figure, ink))
            : Figure(value ?? '–', style: score(figure, ink)),
      ),
    ),
  );
}
