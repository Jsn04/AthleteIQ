import 'package:flutter/services.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'motion.dart';
import 'ui_kit.dart';

/// Every chart in the app is drawn here with a painter. No chart package:
/// four shapes is less code than a dependency, and it keeps the APK small.

/// The readiness gauge. A 270° arc so the gap at the bottom reads as a
/// scale with a start and an end, not as a pie chart.
class ReadinessRing extends StatelessWidget {
  const ReadinessRing({
    super.key,
    required this.score,
    this.size = 132,
    this.label,
    this.stroke = 11,
  });

  /// Null means no check-in yet. It is drawn as a dashed empty track with a
  /// dash in the middle — never as a zero, and never as a red gauge.
  final num? score;
  final double size;
  final String? label;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final colour = AppColors.forScore(score);
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedCount(
        value: score ?? 0,
        builder: (context, v) => CustomPaint(
          painter: _RingPainter(
            value: score == null ? 0 : (v / 100).clamp(0, 1).toDouble(),
            colour: colour,
            stroke: stroke,
            empty: score == null,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  score == null ? '—' : v.round().toString(),
                  style: AppType.numeral(size * 0.33, color: colour),
                ),
                if (label != null)
                  Text(label!, style: AppType.eyebrow(size: size * 0.072)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.colour,
    required this.stroke,
    required this.empty,
  });

  final double value;
  final Color colour;
  final double stroke;
  final bool empty;

  static const _start = math.pi * 0.75;
  static const _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inner = rect.deflate(stroke / 2 + 2);

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.outline;
    canvas.drawArc(inner, _start, _sweep, false, track);

    // Ticks around the track, so the arc reads as a measured scale.
    final tick = Paint()
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = AppColors.hairline;
    final centre = rect.center;
    final r = inner.width / 2;
    for (var i = 0; i <= 10; i++) {
      final a = _start + _sweep * (i / 10);
      final from = Offset(
        centre.dx + math.cos(a) * (r + stroke / 2 + 3),
        centre.dy + math.sin(a) * (r + stroke / 2 + 3),
      );
      final to = Offset(
        centre.dx + math.cos(a) * (r + stroke / 2 + 7),
        centre.dy + math.sin(a) * (r + stroke / 2 + 7),
      );
      canvas.drawLine(from, to, tick);
    }

    if (empty || value <= 0) return;

    // A glow pass under the arc, then the arc itself.
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke + 6
      ..strokeCap = StrokeCap.round
      ..color = colour.withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawArc(inner, _start, _sweep * value, false, glow);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: _start,
        endAngle: _start + _sweep,
        colors: [colour.withValues(alpha: 0.55), colour],
        transform: GradientRotation(_start),
      ).createShader(inner);
    canvas.drawArc(inner, _start, _sweep * value, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.colour != colour || old.empty != empty;
}

/// A line of recent values, no axes. Enough to see a direction.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.colour,
    this.height = 44,
    this.fill = true,
  });

  final List<num> values;
  final Color? colour;
  final double height;
  final bool fill;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 620),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => CustomPaint(
        size: Size.infinite,
        painter: _SparkPainter(
          values: values.map((e) => e.toDouble()).toList(),
          colour: colour ?? AppColors.primaryDark,
          progress: t,
          fill: fill,
        ),
      ),
    ),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.values,
    required this.colour,
    required this.progress,
    required this.fill,
  });

  final List<double> values;
  final Color colour;
  final double progress;
  final bool fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final span = (hi - lo).abs() < 0.001 ? 1.0 : hi - lo;
    final dx = size.width / (values.length - 1);

    Offset at(int i) => Offset(
      dx * i,
      size.height - ((values[i] - lo) / span) * (size.height - 6) - 3,
    );

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final p = at(i), q = at(i - 1);
      // A gentle curve between points; a polyline looks like a stock chart.
      path.cubicTo(
        (q.dx + p.dx) / 2,
        q.dy,
        (q.dx + p.dx) / 2,
        p.dy,
        p.dx,
        p.dy,
      );
    }

    final metrics = path.computeMetrics().toList();
    final shown = Path();
    for (final m in metrics) {
      shown.addPath(m.extractPath(0, m.length * progress), Offset.zero);
    }

    if (fill) {
      final area = Path.from(shown)
        ..lineTo(size.width * progress, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colour.withValues(alpha: 0.26),
              colour.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
    }

    canvas.drawPath(
      shown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = colour,
    );

    if (progress > 0.98) {
      final last = at(values.length - 1);
      canvas.drawCircle(last, 4.5, Paint()..color = AppColors.background);
      canvas.drawCircle(last, 3, Paint()..color = colour);
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.progress != progress || old.values != values;
}

/// Seven bars, one per day. Used for a single metric's recent history.
class MiniBars extends StatelessWidget {
  const MiniBars({
    super.key,
    required this.values,
    required this.max,
    this.colour,
    this.height = 56,
    this.labels = const [],
  });

  final List<num?> values;
  final num max;
  final Color? colour;
  final double height;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final c = colour ?? AppColors.primaryDark;
    return SizedBox(
      height: height + (labels.isEmpty ? 0 : 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: values[i] == null
                            ? 0
                            : (values[i]!.toDouble() / max).clamp(0.04, 1),
                      ),
                      duration: Duration(milliseconds: 420 + i * 55),
                      curve: Curves.easeOutCubic,
                      builder: (context, t, _) => Container(
                        height: math.max(height * t, 3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          gradient: values[i] == null
                              ? null
                              : LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [c.withValues(alpha: 0.45), c],
                                ),
                          color: values[i] == null ? AppColors.outline : null,
                        ),
                      ),
                    ),
                    if (labels.length == values.length) ...[
                      const SizedBox(height: 5),
                      Text(
                        labels[i],
                        style: AppType.eyebrow(
                          size: 9,
                          color: AppColors.inkFaint,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The training-load dial: acute:chronic workload ratio on a 0–2 scale with
/// the safe band drawn in. A number alone means nothing to a coach; the band
/// is the whole point.
class LoadDial extends StatelessWidget {
  const LoadDial({super.key, required this.ratio, this.height = 54});

  final double? ratio;
  final double height;

  static const _low = 0.8;
  static const _high = 1.3;

  @override
  Widget build(BuildContext context) {
    final r = ratio;
    final inBand = r != null && r >= _low && r <= _high;
    final colour = r == null
        ? AppColors.inkFaint
        : inBand
        ? AppColors.success
        : AppColors.warning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              r == null ? '—' : r.toStringAsFixed(2),
              style: AppType.numeral(28, color: colour),
            ),
            const SizedBox(width: 8),
            Text(
              r == null
                  ? 'Not enough history'
                  : inBand
                  ? 'Inside the safe band'
                  : r > _high
                  ? 'Ramping up too fast'
                  // "Under-loaded" is a sports-science word. The coach
                  // wants to know the week has been light.
                  : 'Light week so far',
              style: AppType.body(12.5, color: colour),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            double x(double v) => (v / 2).clamp(0, 1) * w;
            return SizedBox(
              height: 22,
              child: Stack(
                children: [
                  Positioned(
                    top: 8,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppColors.outline,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: x(_low),
                    width: x(_high) - x(_low),
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  if (r != null)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: x(r)),
                      duration: const Duration(milliseconds: 620),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => Positioned(
                        left: (v - 7).clamp(0, w - 14),
                        top: 3,
                        child: Container(
                          width: 14,
                          height: 16,
                          decoration: BoxDecoration(
                            color: colour,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: AppColors.background,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('0', style: AppType.eyebrow(size: 9.5)),
            Text('0.8 – 1.3 SAFE', style: AppType.eyebrow(size: 9.5)),
            Text('2.0', style: AppType.eyebrow(size: 9.5)),
          ],
        ),
      ],
    );
  }
}

/// One bar showing how the squad splits across the four verdicts.
class SquadSplit extends StatelessWidget {
  const SquadSplit({
    super.key,
    required this.ready,
    required this.manage,
    required this.hold,
    required this.noData,
    this.waiting = 0,
  });

  final int ready, manage, hold, noData;

  /// Athletes whose scores are still on the wire. Drawn in its own muted
  /// band so a half-loaded squad never reads as a squad with no data.
  final int waiting;

  @override
  Widget build(BuildContext context) {
    final total = ready + manage + hold + noData + waiting;
    if (total == 0) return const SizedBox.shrink();
    final parts = [
      (ready, AppColors.success, 'Ready'),
      (manage, AppColors.warning, 'Manage'),
      (hold, AppColors.danger, 'Hold back'),
      (noData, AppColors.inkFaint, 'No data'),
      (waiting, AppColors.outline, 'Still reading'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Grows from the left on first paint, and re-grows when the split
        // changes, so a check-in arriving is something you can see rather
        // than a bar that was already a different shape.
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 620),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: t.clamp(0.001, 1),
              child: SizedBox(
                height: 7,
                child: Row(
                  children: [
                    for (final p in parts)
                      if (p.$1 > 0)
                        Expanded(
                          flex: p.$1,
                          child: Container(
                            color: p.$2,
                            margin: const EdgeInsets.only(right: 1.5),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 11),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            // A band with nobody in it is not information, so it is left out
            // rather than shown as a zero.
            for (final p in parts.where((p) => p.$1 > 0))
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: p.$2,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${p.$1} ${p.$3}',
                    style: AppType.body(12.5, color: AppColors.inkMuted),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// The four wellness metrics over the last week, one tab each. Shared by the
/// athlete's own dashboard and the coach's view of them.
class MetricHistoryPanel extends StatefulWidget {
  const MetricHistoryPanel({super.key, required this.rows});

  /// Newest first, as the API returns them.
  final List<Map<String, dynamic>> rows;

  @override
  State<MetricHistoryPanel> createState() => _MetricHistoryPanelState();
}

class _MetricHistoryPanelState extends State<MetricHistoryPanel> {
  static const _metrics = [
    ('energy', 'Energy', AppColors.energy),
    ('sleep', 'Sleep', AppColors.sleep),
    ('soreness', 'Soreness', AppColors.soreness),
    ('mood', 'Mood', AppColors.mood),
  ];

  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final key = _metrics[_i].$1;
    final colour = _metrics[_i].$3;
    // Oldest on the left, which is how a trend is read.
    final recent = widget.rows.take(7).toList().reversed.toList();
    final values = [for (final r in recent) (r[key] as num?)?.toDouble()];
    final labels = [for (final r in recent) _dayLabel(r['date']?.toString())];

    return AppSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Four exclusive options: one connected control, not four
          // loose chips each tinted its own metric colour.
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: [
                for (var i = 0; i < _metrics.length; i++)
                  ButtonSegment(value: i, label: Text(_metrics[i].$2)),
              ],
              selected: {_i},
              showSelectedIcon: false,
              onSelectionChanged: (next) {
                HapticFeedback.selectionClick();
                setState(() => _i = next.first);
              },
            ),
          ),
          const SizedBox(height: 18),
          if (values.whereType<double>().isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Text(
                'No check-ins in the last week.',
                textAlign: TextAlign.center,
                style: AppType.body(13),
              ),
            )
          else
            MiniBars(values: values, max: 10, colour: colour, labels: labels),
        ],
      ),
    );
  }

  static String _dayLabel(String? iso) {
    final d = DateTime.tryParse(iso ?? '');
    if (d == null) return '';
    const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return names[(d.weekday - 1) % 7];
  }
}
