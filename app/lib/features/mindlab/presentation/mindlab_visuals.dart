import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/test_env.dart';
import '../data/exercises.dart';
import 'mind_text.dart';

/// MindLab's colours: AthleteIQ indigo on a dark stage, with greys.
abstract final class MindColors {
  static const stage = Color(0xFF0B0F1A);
  static const raised = Color(0xFF151B27);
  static const indigo = Color(0xFF6366F1);
  static const indigoLight = Color(0xFFA5B4FC);
  static const mist = Color(0xFFE8E8E8);
  static const muted = Color(0xFF8C8C8C);
  static const faint = Color(0xFF3A3A3A);

  static Color forMood(PhaseMood m) => switch (m) {
    PhaseMood.inhale => indigo,
    PhaseMood.hold => indigoLight,
    PhaseMood.exhale => mist,
    PhaseMood.guide => indigo,
  };
}

// ------------------------------------------------------------ Backdrop

/// Soft lights drifting slowly behind a session. [t] is seconds; [breath]
/// (0-1) makes them swell with the breath.
class AmbientBackdrop extends StatelessWidget {
  const AmbientBackdrop({
    super.key,
    required this.t,
    required this.color,
    this.breath = 0.5,
  });
  final double t;
  final Color color;
  final double breath;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _BackdropPainter(t: t, color: color, breath: breath),
      size: Size.infinite,
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter({
    required this.t,
    required this.color,
    required this.breath,
  });
  final double t, breath;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = MindColors.stage);
    void glow(Offset c, double r, Color col, double alpha) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(c, r, [
            col.withValues(alpha: alpha),
            col.withValues(alpha: 0),
          ]),
      );
    }

    final w = size.width, h = size.height;
    final s = 0.85 + 0.3 * breath;
    glow(
      Offset(
        w * (0.25 + 0.12 * math.sin(t * 0.13)),
        h * (0.3 + 0.08 * math.cos(t * 0.11)),
      ),
      w * 0.75 * s,
      color,
      0.16,
    );
    glow(
      Offset(
        w * (0.8 + 0.1 * math.cos(t * 0.09)),
        h * (0.72 + 0.07 * math.sin(t * 0.12)),
      ),
      w * 0.7 * s,
      MindColors.indigoLight,
      0.09,
    );
    glow(
      Offset(w * (0.5 + 0.2 * math.sin(t * 0.07)), h * 0.05),
      w * 0.5,
      Colors.white,
      0.035,
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.t != t || old.color != color || old.breath != breath;
}

// ----------------------------------------------------------------- Box

/// Box breathing: a square traced one side per phase, with a glowing dot
/// and a fading trail. [labels] adds "breathe in / hold" round the sides.
class BoxBreathPainter extends CustomPainter {
  BoxBreathPainter({
    required this.side,
    required this.progress,
    required this.color,
    this.labels = true,
  });
  final int side;
  final double progress;
  final Color color;
  final bool labels;

  static List<String> get _names => [
    MindText.breatheIn,
    MindText.holdLower,
    MindText.breatheOut,
    MindText.holdLower,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide * (labels ? 0.6 : 0.62);
    final k = s / 180;
    final o = Offset((size.width - s) / 2, (size.height - s) / 2);
    final corners = [o, o + Offset(s, 0), o + Offset(s, s), o + Offset(0, s)];

    // A soft fill that grows with the breath in and shrinks on the way out.
    final breath = switch (side) {
      0 => progress,
      1 => 1.0,
      2 => 1 - progress,
      _ => 0.0,
    };
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: o + Offset(s / 2, s / 2),
          width: s * (0.35 + 0.55 * breath),
          height: s * (0.35 + 0.55 * breath),
        ),
        Radius.circular(18 * k),
      ),
      Paint()..color = color.withValues(alpha: 0.07 + 0.08 * breath),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(o & Size(s, s), Radius.circular(14 * k)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..color = MindColors.faint,
    );
    for (var i = 0; i < 4; i++) {
      // Sides already done this round stay softly lit.
      final alpha = i < side ? 0.4 : (i == side ? 0.25 : 0.12);
      canvas.drawLine(
        corners[i],
        corners[(i + 1) % 4],
        Paint()
          ..strokeWidth = 1.5 * k + (i < side ? 0.5 : 0)
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        corners[i],
        4 * k,
        Paint()..color = color.withValues(alpha: i <= side ? 0.7 : 0.3),
      );
    }
    final a = corners[side], b = corners[(side + 1) % 4];
    final dot = Offset.lerp(a, b, progress)!;
    // The trail: bright at the dot, fading back to the corner.
    canvas.drawLine(
      a,
      dot,
      Paint()
        ..strokeWidth = 3.5 * k
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(a, dot, [
          color.withValues(alpha: 0.1),
          color,
        ]),
    );
    if (labels) {
      final spots = [
        (o + Offset(s / 2, -24), 0),
        (o + Offset(s + 14, s / 2), 1),
        (o + Offset(s / 2, s + 24), 0),
        (o + Offset(-14, s / 2), -1),
      ];
      for (var i = 0; i < 4; i++) {
        final tp = TextPainter(
          text: TextSpan(
            text: _names[i],
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: i == side ? FontWeight.w800 : FontWeight.w500,
              color: i == side ? color : MindColors.muted,
              letterSpacing: 0.6,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final (at, align) = spots[i];
        final dx = switch (align) {
          1 => 0.0,
          -1 => -tp.width,
          _ => -tp.width / 2,
        };
        tp.paint(canvas, at + Offset(dx, -tp.height / 2));
      }
    }
    canvas
      ..drawCircle(
        dot,
        12 * k,
        Paint()
          ..color = color.withValues(alpha: 0.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 * k),
      )
      ..drawCircle(dot, 7 * k, Paint()..color = color)
      ..drawCircle(dot, 3.5 * k, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(BoxBreathPainter old) =>
      old.side != side || old.progress != progress || old.color != color;
}

// ----------------------------------------------------------------- Orb

/// 4-7-8: a living orb that fills on the breath in, shimmers while held
/// and sends ripples out on the long breath out.
class OrbPainter extends CustomPainter {
  OrbPainter({
    required this.scale,
    required this.mood,
    required this.t,
    required this.color,
  });

  /// 0.5 (empty) to 1 (full).
  final double scale;
  final PhaseMood mood;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final full = size.shortestSide * 0.4;
    final r = full * scale;

    // Ripples on the breath out.
    if (mood == PhaseMood.exhale) {
      for (var i = 0; i < 3; i++) {
        final p = (t * 0.45 + i / 3) % 1;
        canvas.drawCircle(
          c,
          r * (1 + 0.55 * p),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = color.withValues(alpha: 0.35 * (1 - p)),
        );
      }
    }
    // Halo.
    canvas.drawCircle(
      c,
      r * 1.35,
      Paint()
        ..shader = ui.Gradient.radial(c, r * 1.35, [
          color.withValues(alpha: 0.22),
          color.withValues(alpha: 0),
        ]),
    );
    // The orb's edge moves gently, like something breathing.
    final path = Path();
    const n = 90;
    for (var i = 0; i <= n; i++) {
      final a = i / n * 2 * math.pi;
      final wobble =
          1 +
          0.03 * math.sin(3 * a + t * 1.1) +
          0.02 * math.sin(5 * a - t * 0.8);
      final p = c + Offset(math.cos(a), math.sin(a)) * r * wobble;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas
      ..drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.radial(
            c + Offset(-r * 0.3, -r * 0.35),
            r * 1.4,
            [color.withValues(alpha: 0.55), color.withValues(alpha: 0.08)],
          ),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color.withValues(alpha: 0.6),
      );
    // While holding, small lights circle the orb.
    if (mood == PhaseMood.hold) {
      for (var i = 0; i < 6; i++) {
        final a = t * 0.7 + i * math.pi / 3;
        final p = c + Offset(math.cos(a), math.sin(a)) * r * 1.16;
        canvas.drawCircle(
          p,
          3,
          Paint()
            ..color = color.withValues(alpha: 0.4 + 0.4 * (i.isEven ? 1 : 0)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(OrbPainter old) =>
      old.scale != scale ||
      old.t != t ||
      old.mood != mood ||
      old.color != color;
}

// --------------------------------------------------------------- Lungs

/// Physiological sigh: two lungs filling with a moving surface, topped up
/// by the sniff, then emptied on the long breath out.
class LungsPainter extends CustomPainter {
  LungsPainter({required this.fill, required this.t, required this.color});

  /// 0 (empty) to 1 (full).
  final double fill;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 200 x 170 grid, scaled to fit.
    final k = math.min(size.width / 200, size.height / 170);
    canvas
      ..save()
      ..translate((size.width - 200 * k) / 2, (size.height - 170 * k) / 2)
      ..scale(k);

    Path lung(bool left) {
      final p = Path()
        ..moveTo(78, 34)
        ..cubicTo(52, 20, 18, 46, 12, 96)
        ..cubicTo(8, 132, 22, 160, 52, 160)
        ..cubicTo(70, 160, 84, 152, 86, 138)
        ..lineTo(86, 54)
        ..cubicTo(86, 42, 84, 36, 78, 34)
        ..close();
      if (left) return p;
      return p.transform(
        (Matrix4.identity()
              ..translateByDouble(200, 0, 0, 1)
              ..scaleByDouble(-1, 1, 1, 1))
            .storage,
      );
    }

    // Windpipe.
    final pipe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = MindColors.faint;
    canvas
      ..drawLine(const Offset(100, 4), const Offset(100, 40), pipe)
      ..drawPath(
        Path()
          ..moveTo(100, 40)
          ..quadraticBezierTo(100, 50, 84, 58)
          ..moveTo(100, 40)
          ..quadraticBezierTo(100, 50, 116, 58),
        pipe,
      );

    final level = 165 - 132 * fill.clamp(0.0, 1.0);
    for (final left in [true, false]) {
      final shape = lung(left);
      canvas.drawPath(shape, Paint()..color = MindColors.raised);
      canvas
        ..save()
        ..clipPath(shape);
      // The surface ripples while air moves.
      final wave = Path()..moveTo(0, 170);
      for (double x = 0; x <= 200; x += 4) {
        final y =
            level +
            3.5 * math.sin(x / 200 * 4 * math.pi + t * 2.6 + (left ? 0 : 1.3));
        wave.lineTo(x, y);
      }
      wave
        ..lineTo(200, 170)
        ..close();
      canvas
        ..drawPath(
          wave,
          Paint()
            ..shader = ui.Gradient.linear(
              const Offset(0, 170),
              Offset(0, level),
              [color, color.withValues(alpha: 0.5)],
            ),
        )
        ..restore()
        ..drawPath(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = color.withValues(alpha: 0.5),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LungsPainter old) =>
      old.fill != fill || old.t != t || old.color != color;
}

// ---------------------------------------------------------------- Body

/// Body scan: a figure with the part being relaxed lit and a soft scan
/// line resting on it; parts already done stay faintly lit.
class BodyPainter extends CustomPainter {
  BodyPainter({
    required this.part,
    required this.whole,
    required this.color,
    this.t = 0,
  });

  /// 0 feet … 6 neck & jaw; null before the scan starts.
  final int? part;
  final bool whole;
  final Color color;
  final double t;

  static RRect _r(double x, double y, double w, double h, double rad) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(rad));

  // Each body part, as shapes; index matches the scan's order.
  static final _shapes = <List<RRect>>[
    [_r(20, 164, 26, 14, 7), _r(44, 164, 26, 14, 7)], // feet
    [_r(24, 129, 18, 38, 7), _r(48, 129, 18, 38, 7)], // calves
    [_r(24, 97, 18, 34, 7), _r(48, 97, 18, 34, 7)], // thighs
    [_r(23, 82, 44, 18, 8)], // hips & core
    [_r(25, 36, 40, 48, 10)], // chest
    [_r(8, 38, 15, 48, 7), _r(67, 38, 15, 48, 7)], // arms
    [_r(39, 27, 12, 10, 4)], // neck
  ];
  static const _centres = [171.0, 148, 114, 91, 60, 62, 22];

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 90 x 210 grid, scaled to fit.
    final k = math.min(size.width / 90, size.height / 210);
    canvas
      ..save()
      ..translate((size.width - 90 * k) / 2, (size.height - 210 * k) / 2)
      ..scale(k);

    final pulse = 0.5 + 0.5 * math.sin(t * 2.2);
    final head = Rect.fromCircle(center: const Offset(45, 15), radius: 13);
    final base = Paint()..color = MindColors.raised;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = MindColors.faint;
    Paint lit(double a) => Paint()..color = color.withValues(alpha: a);
    final litEdge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final glow = Paint()
      ..color = color.withValues(alpha: 0.35 + 0.3 * pulse)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    void shape(void Function(Paint) draw, int i) {
      final now = whole || i == part;
      final done = !now && part != null && i < part!;
      if (now) draw(glow);
      draw(now ? lit(0.55) : (done ? lit(0.2) : base));
      draw(now ? litEdge : edge);
    }

    for (var i = 0; i < _shapes.length; i++) {
      for (final s in _shapes[i]) {
        shape((p) => canvas.drawRRect(s, p), i);
      }
    }
    shape((p) => canvas.drawOval(head, p), 6);

    // The scan line rests on the part being relaxed.
    final at = part;
    if (at != null && !whole) {
      final y = _centres[at] + 3 * math.sin(t * 1.6);
      canvas.drawRect(
        Rect.fromLTWH(-6, y - 10, 102, 20),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, y - 10),
            Offset(0, y + 10),
            [
              color.withValues(alpha: 0),
              color.withValues(alpha: 0.28),
              color.withValues(alpha: 0),
            ],
            const [0, 0.5, 1],
          ),
      );
      canvas.drawLine(
        Offset(-6, y),
        Offset(96, y),
        Paint()
          ..strokeWidth = 1
          ..color = color.withValues(alpha: 0.7),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BodyPainter old) =>
      old.part != part ||
      old.whole != whole ||
      old.t != t ||
      old.color != color;
}

// --------------------------------------------------------------- Track

/// Pre-competition visualisation: a dot going once round a softly glowing
/// oval track over the whole session, passing a marker at each step.
class TrackPainter extends CustomPainter {
  TrackPainter({
    required this.done,
    required this.steps,
    required this.step,
    required this.color,
    this.thin = false,
  });

  /// 0-1 of the whole session.
  final double done;
  final int steps, step;
  final Color color;

  /// Lighter lines for the small preview.
  final bool thin;

  /// The line round the oval, from the bottom centre, anticlockwise.
  static Path track(Rect r) {
    final rad = r.height / 2;
    final cx = r.center.dx;
    return Path()
      ..moveTo(cx, r.bottom)
      ..lineTo(r.right - rad, r.bottom)
      ..arcTo(
        Rect.fromCircle(
          center: Offset(r.right - rad, r.center.dy),
          radius: rad,
        ),
        math.pi / 2,
        -math.pi,
        false,
      )
      ..lineTo(r.left + rad, r.top)
      ..arcTo(
        Rect.fromCircle(center: Offset(r.left + rad, r.center.dy), radius: rad),
        -math.pi / 2,
        -math.pi,
        false,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = thin ? 1.0 : 1.6;
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * 0.84,
      height: size.width * 0.84 * 0.55,
    );
    // The oval track: a wide soft glow under a thin line.
    final path = track(rect);
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thin ? 7 : 16
          ..color = color.withValues(alpha: 0.13)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, thin ? 4 : 10),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = MindColors.faint,
      );

    final metric = track(rect).computeMetrics().first;
    final len = metric.length;
    final at = len * done.clamp(0.0, 1.0);
    // A marker for each step; passed ones are lit.
    if (!thin) {
      for (var i = 1; i < steps; i++) {
        final p = metric.getTangentForOffset(len * i / steps)!.position;
        canvas.drawCircle(
          p,
          4,
          Paint()..color = i <= step ? color : MindColors.faint,
        );
      }
    }
    // The dot's trail and the dot.
    final trail = metric.extractPath(math.max(0, at - len * 0.18), at);
    final from = metric.getTangentForOffset(math.max(0, at - len * 0.18))!;
    final to = metric.getTangentForOffset(at)!;
    canvas.drawPath(
      trail,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thin ? 2.5 : 4
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(from.position, to.position, [
          color.withValues(alpha: 0),
          color,
        ]),
    );
    final dot = to.position;
    canvas
      ..drawCircle(
        dot,
        thin ? 6 : 11,
        Paint()
          ..color = color.withValues(alpha: 0.5)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, thin ? 3 : 6),
      )
      ..drawCircle(dot, thin ? 3.5 : 7, Paint()..color = color)
      ..drawCircle(dot, thin ? 1.6 : 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(TrackPainter old) =>
      old.done != done || old.step != step || old.color != color;
}

// ------------------------------------------------------------- Preview

/// A small looping picture of an exercise for its card on the MindLab
/// page. Still when the phone asks for less motion.
class ExercisePreview extends StatefulWidget {
  const ExercisePreview({super.key, required this.kind, this.size = 64});
  final ExerciseKind kind;
  final double size;

  @override
  State<ExercisePreview> createState() => _ExercisePreviewState();
}

class _ExercisePreviewState extends State<ExercisePreview>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (inFlutterTest || MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0.3;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    width: widget.size,
    height: widget.size,
    decoration: BoxDecoration(
      color: MindColors.stage,
      borderRadius: BorderRadius.circular(18),
    ),
    clipBehavior: Clip.antiAlias,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final v = _c.value;
        final t = v * 8;
        const color = MindColors.indigo;
        final painter = switch (widget.kind) {
          ExerciseKind.box => BoxBreathPainter(
            side: (v * 4).floor() % 4,
            progress: (v * 4) % 1,
            color: color,
            labels: false,
          ),
          ExerciseKind.circle => OrbPainter(
            scale: 0.62 + 0.38 * (0.5 - 0.5 * math.cos(v * 2 * math.pi)),
            mood: v < 0.5 ? PhaseMood.inhale : PhaseMood.exhale,
            t: t,
            color: color,
          ),
          ExerciseKind.sigh => LungsPainter(
            fill: 0.5 - 0.5 * math.cos(v * 2 * math.pi),
            t: t,
            color: color,
          ),
          ExerciseKind.bodyScan => BodyPainter(
            part: (v * 7).floor() % 7,
            whole: false,
            color: color,
            t: t,
          ),
          ExerciseKind.visualise => TrackPainter(
            done: v,
            steps: 8,
            step: (v * 8).floor(),
            color: color,
            thin: true,
          ),
        };
        return Padding(
          padding: const EdgeInsets.all(8),
          child: CustomPaint(painter: painter, size: Size.infinite),
        );
      },
    ),
  );
}
