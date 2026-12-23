import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The app's loading indicator: the readiness ring, drawn before it has a
/// number to show.
///
/// A stock spinner says "something is happening". This says "we are reading
/// your athletes" — it is the same arc, the same ticks and the same glow the
/// score lands in, so the wait and the answer are one shape rather than two.
class BoltLoader extends StatefulWidget {
  const BoltLoader({
    super.key,
    this.size = 34,
    this.colour,
    this.semanticsLabel = 'Loading',
  });

  /// Small white version for a button that is working.
  const BoltLoader.onButton({super.key, this.size = 22})
    : colour = Colors.white,
      semanticsLabel = 'Working';

  final double size;
  final Color? colour;
  final String semanticsLabel;

  @override
  State<BoltLoader> createState() => _BoltLoaderState();
}

class _BoltLoaderState extends State<BoltLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: widget.semanticsLabel,
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _RingPainter(
            turn: still ? null : _c,
            colour: widget.colour ?? AppColors.primaryDark,
            track: AppColors.outline,
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.turn, required this.colour, required this.track})
    : super(repaint: turn);

  final Animation<double>? turn;
  final Color colour;
  final Color track;

  static const _start = math.pi * 0.75;
  static const _full = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final t = turn?.value ?? 0.35;
    final stroke = size.width * 0.12;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    canvas.drawArc(
      rect,
      _start,
      _full,
      false,
      Paint()
        ..color = track
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    // A short arc that runs the track and eases at both ends, so the motion
    // has a beat instead of sliding at one speed.
    final head = Curves.easeInOutCubic.transform((t * 2) % 1);
    final grow = t < 0.5 ? head : 1 - head;
    final sweep = _full * (0.12 + 0.5 * grow);
    final from = _start + _full * ((t * 1.6) % 1);

    canvas.drawArc(
      rect,
      from,
      sweep,
      false,
      Paint()
        ..color = colour.withValues(alpha: 0.35)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * 0.9),
    );
    canvas.drawArc(
      rect,
      from,
      sweep,
      false,
      Paint()
        ..color = colour
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.colour != colour || old.track != track;
}

/// A full-page wait, with a line saying what is being waited on. Used where
/// a skeleton would be dishonest because we do not yet know the shape of
/// what is coming.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const BoltLoader(size: 46),
        if (message != null) ...[
          const SizedBox(height: 18),
          Text(message!, style: AppType.body(13.5)),
        ],
      ],
    ),
  );
}
