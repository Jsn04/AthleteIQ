import 'package:material_ui/material_ui.dart';

import '../../../core/ui/kit.dart';
import '../data/performance.dart';

/// What results, the coach's notes and the check-ins say together.
class PictureView extends StatelessWidget {
  const PictureView(this.picture, {super.key});

  final Picture picture;

  @override
  Widget build(BuildContext context) {
    final ink = Tw.risk(picture.level, none: Tw.indigo400);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 6),
      decoration: BoxDecoration(
        color: Tw.riskFill(picture.level).withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            picture.title,
            style: tx(20, ink, weight: bold, tracking: tight, height: 1.25),
          ),
          const SizedBox(height: 5),
          Text(picture.text, style: tx(15, Tw.ink, height: 1.5)),
          const SizedBox(height: 8),
          for (final (i, p) in picture.parts.indexed) ...[
            if (i > 0) Divider(height: 1, color: Tw.gray700),
            _part(p),
          ],
        ],
      ),
    );
  }

  Widget _part(PicturePart p) {
    final ink = Tw.risk(p.level, none: Tw.indigo400);
    final (icon, way) = switch (p.direction) {
      'better' => (Icons.trending_up_rounded, 'going up'),
      'worse' => (Icons.trending_down_rounded, 'going down'),
      _ => (Icons.trending_flat_rounded, 'steady'),
    };
    return Semantics(
      label: '${p.label}, $way. ${p.text}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Icon(icon, color: ink, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.label, style: tx(13, Tw.gray400, weight: semibold)),
                  const SizedBox(height: 1),
                  Text(p.text, style: tx(14.5, Tw.ink, height: 1.4)),
                ],
              ),
            ),
            if (p.points.length > 1) ...[
              const SizedBox(width: 12),
              OnSeen(
                builder: (_, t, _) => CustomPaint(
                  painter: _Spark(p.points, Tw.riskFill(p.level), t),
                  size: const Size(64, 30),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Spark extends CustomPainter {
  _Spark(this.points, this.colour, this.t);

  final List<double> points;
  final Color colour;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final low = points.reduce((a, b) => a < b ? a : b);
    final gap = points.reduce((a, b) => a > b ? a : b) - low;
    Offset at(int i) => Offset(
      3 + i / (points.length - 1) * (size.width - 6),
      size.height -
          3 -
          (gap == 0 ? .5 : (points[i] - low) / gap) * (size.height - 6),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas
      ..clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height))
      ..drawPath(
        path,
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2.4,
      )
      ..drawCircle(at(points.length - 1), 3, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(_Spark old) => true;
}
