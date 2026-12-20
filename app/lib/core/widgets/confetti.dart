import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A short, one-off burst from the top of its area, for the moment a
/// check-in lands. Purely decorative, and it does not catch taps.
///
/// Worth the code: the check-in is the one thing the whole product depends
/// on an athlete doing every day, and twenty seconds of questions should end
/// in something other than a page going quiet.
class Confetti extends StatefulWidget {
  const Confetti({super.key, this.pieces = 70});

  final int pieces;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _Piece {
  _Piece(math.Random r)
    : x = r.nextDouble(),
      vx = (r.nextDouble() - 0.5) * 0.5,
      vy = 0.15 + r.nextDouble() * 0.35,
      spin = (r.nextDouble() - 0.5) * 14,
      wobble = r.nextDouble() * math.pi * 2,
      w = 6 + r.nextDouble() * 6,
      h = 4 + r.nextDouble() * 4,
      color = _colors[r.nextInt(_colors.length)];

  /// The brand's indigo and violet, with the readiness green and a little
  /// white. No red — this only ever fires on good news.
  static List<Color> get _colors => const [
    Brand.indigo,
    Brand.indigoLight,
    Brand.violet,
    Brand.green,
    Brand.white,
    Brand.sky,
  ];

  final double x, vx, vy, spin, wobble, w, h;
  final Color color;
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..forward();
  late final List<_Piece> _pieces = List.generate(
    widget.pieces,
    (_) => _Piece(_random),
  );
  static final _random = math.Random(7);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(
        size: Size.infinite,
        painter: _ConfettiPainter(_pieces, _c.value),
      ),
    ),
  );
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final fade = t < 0.75 ? 1.0 : (1 - t) / 0.25;
    final paint = Paint();
    for (final p in pieces) {
      // Shoot up a little, then fall with gravity and a gentle sway.
      final time = t * 2.4;
      final y = (-0.05 - p.vy * time + 0.55 * time * time) * size.height;
      final x =
          (p.x + p.vx * time) * size.width + math.sin(p.wobble + time * 6) * 10;
      if (y > size.height) continue;
      paint.color = p.color.withValues(alpha: fade);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.spin * time);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.w, height: p.h),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
