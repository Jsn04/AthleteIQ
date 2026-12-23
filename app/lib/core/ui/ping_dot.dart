import 'package:material_ui/material_ui.dart';

import '../widgets/motion.dart' show stillness;
import 'tw.dart';

/// A dot that keeps sending out a ring.
class PingDot extends StatefulWidget {
  const PingDot({super.key, this.colour = Tw.emerald500, this.size = 8});

  final Color colour;
  final double size;

  @override
  State<PingDot> createState() => _PingDotState();
}

class _PingDotState extends State<PingDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    stillness(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox.square(
      dimension: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final t = const Cubic(0, 0, .2, 1).transform(_c.value);
              return Transform.scale(
                scale: 1 + t,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.colour.withValues(alpha: .75 * (1 - t)),
                  ),
                ),
              );
            },
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.colour,
            ),
          ),
        ],
      ),
    ),
  );
}
