import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'kit.dart';

/// One line on a [TrendChart].
class Series {
  const Series(
    this.name,
    this.key,
    this.colour, {
    this.width = 2,
    this.dots = true,
    this.filled = false,
  });

  final String name;
  final String key;
  final Color colour;
  final double width;
  final bool dots;

  /// Shaded down to the axis, fading out.
  final bool filled;
}

/// Energy, sleep, soreness and mood as smooth lines on a 0–10 grid, drawn
/// from left to right the first time they are seen. Touch it to read a day.
class TrendChart extends StatefulWidget {
  const TrendChart({
    super.key,
    required this.rows,
    required this.series,
    this.height = 260,
    this.max = 10,
    this.axis = 22,
    this.legend = true,
    this.dots = true,
  });

  /// Oldest first. Each row has a `date` to print and a value per series key.
  final List<Map<String, dynamic>> rows;
  final List<Series> series;
  final double height;
  final double max;

  /// Room for the numbers on the left.
  final double axis;

  final bool legend;

  /// A mark on every day. Too many for a month.
  final bool dots;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _picked;

  void _pick(double x, double width) {
    final n = widget.rows.length;
    if (n == 0) return;
    final plot = width - widget.axis - 5 - _Lines.right;
    final i = n == 1 ? 0 : ((x - widget.axis - 5) / plot * (n - 1)).round();
    final to = i.clamp(0, n - 1);
    if (to == _picked) return;
    HapticFeedback.selectionClick();
    setState(() => _picked = to);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Chart of ${widget.series.map((s) => s.name).join(', ')}',
    child: Column(
      children: [
        LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _pick(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) =>
                _pick(d.localPosition.dx, box.maxWidth),
            child: Stack(
              children: [
                SizedBox(
                  height: widget.height - (widget.legend ? 34 : 0),
                  width: box.maxWidth,
                  child: OnSeen(
                    duration: const Duration(milliseconds: 1500),
                    builder: (context, t, _) => CustomPaint(
                      painter: _Lines(
                        rows: widget.rows,
                        series: widget.series,
                        max: widget.max,
                        t: t,
                        picked: _picked,
                        axis: widget.axis,
                        dots: widget.dots,
                        look: Look.on,
                      ),
                    ),
                  ),
                ),
                if (_picked != null && _picked! < widget.rows.length)
                  Positioned(
                    top: 4,
                    left: _picked! < widget.rows.length / 2
                        ? null
                        : widget.axis,
                    right: _picked! < widget.rows.length / 2 ? 4 : null,
                    child: _Reading(widget.rows[_picked!], widget.series),
                  ),
              ],
            ),
          ),
        ),
        if (widget.legend) const SizedBox(height: 10),
        if (widget.legend)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 6,
            children: [
              for (final s in widget.series)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: s.colour,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      s.name,
                      style: tx(12.5, Tw.gray400, weight: FontWeight.w500),
                    ),
                  ],
                ),
            ],
          ),
      ],
    ),
  );
}

class _Reading extends StatelessWidget {
  const _Reading(this.row, this.series);

  final Map<String, dynamic> row;
  final List<Series> series;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Tw.gray850,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${row['date'] ?? ''}',
            style: tx(12.5, Tw.gray500, weight: semibold),
          ),
          for (final s in series)
            if (row[s.key] != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: s.colour,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text('${s.name}  ', style: tx(13, Tw.gray400)),
                  Text(
                    '${row[s.key]}',
                    style: tx(13, Tw.ink, weight: semibold),
                  ),
                ],
              ),
        ],
      ),
    ),
  );
}

class _Lines extends CustomPainter {
  _Lines({
    required this.rows,
    required this.series,
    required this.max,
    required this.t,
    required this.picked,
    required this.axis,
    required this.dots,
    required this.look,
  });

  double get left => axis + 5;
  static const right = 5.0, top = 6.0, bottom = 22.0;

  final List<Map<String, dynamic>> rows;
  final List<Series> series;
  final double max;
  final double t;
  final int? picked;
  final double axis;
  final bool dots;

  /// Dark or light, so a switch redraws it.
  final Look look;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    double x(int i) => rows.length == 1
        ? plot.center.dx
        : plot.left + plot.width * i / (rows.length - 1);
    double y(num v) => plot.bottom - plot.height * (v / max).clamp(0, 1);

    void text(String s, Offset at, {bool centre = false}) {
      final p = TextPainter(
        text: TextSpan(text: s, style: tx(11, look.faint, height: 1)),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(
        canvas,
        Offset(at.dx - (centre ? p.width / 2 : p.width), at.dy - p.height / 2),
      );
    }

    final grid = Paint()..color = look.line;
    for (final v in const [0, 5, 10]) {
      final at = y(v);
      canvas.drawLine(Offset(plot.left, at), Offset(plot.right, at), grid);
      text('$v', Offset(left - 8, at));
    }

    // As many dates as fit without touching.
    final every = (rows.length / (plot.width / 52)).ceil().clamp(1, 999);
    for (var i = 0; i < rows.length; i += every) {
      final at = x(i).clamp(plot.left + 14, plot.right - 12).toDouble();
      text(
        '${rows[i]['date'] ?? ''}',
        Offset(at, size.height - 8),
        centre: true,
      );
    }

    if (picked case final i? when i < rows.length) {
      canvas.drawLine(
        Offset(x(i), plot.top),
        Offset(x(i), plot.bottom),
        Paint()..color = look.edge,
      );
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, 0, plot.left - 4 + (plot.width + 12) * t, size.height),
    );
    for (final s in series) {
      final points = [
        for (final (i, r) in rows.indexed)
          if (r[s.key] is num) Offset(x(i), y(r[s.key] as num)),
      ];
      if (points.isEmpty) continue;
      final line = _smooth(points);
      if (s.filled) {
        canvas.drawPath(
          Path.from(line)
            ..lineTo(points.last.dx, plot.bottom)
            ..lineTo(points.first.dx, plot.bottom)
            ..close(),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                s.colour.withValues(alpha: .3),
                s.colour.withValues(alpha: 0),
              ],
            ).createShader(plot),
        );
      }
      canvas.drawPath(
        line,
        Paint()
          ..color = s.colour
          ..strokeWidth = s.width + .5
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
      // One point has no line to show it by.
      for (final p
          in (dots && s.dots) || points.length == 1
              ? points
              : const <Offset>[]) {
        canvas
          ..drawCircle(p, 3, Paint()..color = look.card)
          ..drawCircle(
            p,
            3,
            Paint()
              ..color = s.colour
              ..strokeWidth = 1.6
              ..style = PaintingStyle.stroke,
          );
      }
      if (picked case final i? when i < rows.length) {
        if (rows[i][s.key] case final num v) {
          final at = Offset(x(i), y(v));
          canvas
            ..drawCircle(
              at,
              10,
              Paint()..color = s.colour.withValues(alpha: .2),
            )
            ..drawCircle(at, 5, Paint()..color = s.colour);
        }
      }
    }
    canvas.restore();
  }

  /// A curve that never overshoots its points, so a line between two sevens
  /// does not bulge up to an eight nobody answered.
  Path _smooth(List<Offset> p) {
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    if (p.length < 3) {
      for (final q in p.skip(1)) {
        path.lineTo(q.dx, q.dy);
      }
      return path;
    }
    final n = p.length;
    final slope = [
      for (var i = 0; i < n - 1; i++)
        (p[i + 1].dy - p[i].dy) / (p[i + 1].dx - p[i].dx),
    ];
    final m = List<double>.filled(n, 0);
    m[0] = slope.first;
    m[n - 1] = slope.last;
    for (var i = 1; i < n - 1; i++) {
      final a = slope[i - 1], b = slope[i];
      m[i] = a * b <= 0 ? 0 : 2 * a * b / (a + b);
    }
    for (var i = 0; i < n - 1; i++) {
      final h = (p[i + 1].dx - p[i].dx) / 3;
      path.cubicTo(
        p[i].dx + h,
        p[i].dy + m[i] * h,
        p[i + 1].dx - h,
        p[i + 1].dy - m[i + 1] * h,
        p[i + 1].dx,
        p[i + 1].dy,
      );
    }
    return path;
  }

  @override
  bool shouldRepaint(_Lines old) =>
      old.t != t ||
      old.picked != picked ||
      old.rows != rows ||
      old.look != look;
}
