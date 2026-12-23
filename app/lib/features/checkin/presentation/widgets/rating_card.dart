import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/web/web_kit.dart';
import 'chips.dart';

/// One rating. It starts empty: a slider that begins at 5 gets sent as 5 by
/// anyone in a hurry. Earlier answers only appear once this one is given, so
/// they inform the athlete without steering the answer.
class RatingCard extends StatelessWidget {
  const RatingCard({
    super.key,
    required this.metric,
    required this.value,
    required this.past,
    required this.onRate,
    this.extra,
  });

  final Metric metric;
  final int? value;
  final CheckinHistory past;
  final ValueChanged<int> onRate;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final m = metric;
    final rated = value;
    return WebCard(
      padding: const EdgeInsets.all(16),
      border: rated == null ? Tw.gray700 : Tw.gray600,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: m.track.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: MetricIcon(m),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.label,
                      style: tx(16, Colors.white, weight: black, height: 1.25),
                    ),
                    const SizedBox(height: 4),
                    Text(m.ask, style: tx(12, Tw.gray400, height: 1.375)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text.rich(
                TextSpan(
                  text: rated == null ? '– ' : '$rated',
                  style: rated == null
                      ? tx(14, Tw.gray500, weight: black, height: 1.4)
                      : tx(30, m.colour, weight: black, height: 1),
                  children: [
                    TextSpan(
                      text: '/10',
                      style: tx(14, Tw.gray500, weight: bold, height: 1),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RatingSlider(metric: m, value: rated, onRate: onRate),
          Row(
            children: [
              Expanded(
                child: Text(
                  '1 · ${m.low}',
                  style: tx(11, Tw.gray400, weight: bold),
                ),
              ),
              Text('${m.high} · 10', style: tx(11, Tw.gray400, weight: bold)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Tw.gray700.withValues(alpha: .7)),
              ),
            ),
            child: rated == null
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      m.why,
                      style: tx(12, Tw.gray400, height: relaxed),
                    ),
                  )
                : _reading(m, rated),
          ),
          if (extra != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: DropIn(child: extra!),
            ),
        ],
      ),
    );
  }

  Widget _reading(Metric m, int rated) {
    final versus = past.compare(m, rated);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.wordFor(rated), style: tx(14, Colors.white, weight: bold)),
              const SizedBox(height: 2),
              Text(
                versus?.text ?? 'Your usual shows after 3 check-ins',
                style: tx(12, versus?.tone.colour ?? Tw.gray400, weight: bold),
              ),
            ],
          ),
        ),
        if (past.before.isNotEmpty) ...[
          const SizedBox(width: 12),
          _Week(metric: m, before: past.before, value: rated),
        ],
      ],
    );
  }
}

/// The last seven check-ins as small bars, oldest first, with today's last.
class _Week extends StatelessWidget {
  const _Week({
    required this.metric,
    required this.before,
    required this.value,
  });

  final Metric metric;
  final List<Map<String, dynamic>> before;
  final int value;

  @override
  Widget build(BuildContext context) {
    final bars = [
      for (final r in before.take(6).toList().reversed)
        if (r[metric.key] case final num v) v,
      value,
    ];
    return Semantics(
      label: 'Your last ${bars.length} ratings: ${bars.join(', ')}',
      child: SizedBox(
        height: 32,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, v) in bars.indexed)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 10,
                  height: 3.2 * v,
                  decoration: BoxDecoration(
                    color: metric.track.withValues(
                      alpha: i == bars.length - 1 ? 1 : .35,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The site's slider: a thin track and a ringed thumb, grey until it is used.
/// It answers a tap or a sideways drag, never a scroll that happens to start
/// on it, because that would fill in a rating nobody gave.
class RatingSlider extends StatelessWidget {
  const RatingSlider({
    super.key,
    required this.metric,
    required this.value,
    required this.onRate,
  });

  final Metric metric;
  final int? value;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) => Semantics(
    slider: true,
    label: metric.ask,
    value: value == null
        ? 'Not rated yet'
        : '$value out of 10, ${metric.wordFor(value!)}',
    onIncrease: () => _set(value == null ? 5 : value! + 1),
    onDecrease: () => _set(value == null ? 5 : value! - 1),
    child: LayoutBuilder(
      builder: (context, box) {
        void at(Offset p) =>
            _set(1 + ((p.dx - 12) / (box.maxWidth - 24) * 9).round());
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => at(d.localPosition),
          onHorizontalDragStart: (d) => at(d.localPosition),
          onHorizontalDragUpdate: (d) => at(d.localPosition),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: (value ?? 5).toDouble()),
            duration: const Duration(milliseconds: 120),
            builder: (context, v, _) => CustomPaint(
              size: Size(box.maxWidth, 44),
              painter: _SliderPainter(
                (v - 1) / 9,
                value == null ? null : metric.track,
              ),
            ),
          ),
        );
      },
    ),
  );

  void _set(int to) {
    final v = to.clamp(1, 10);
    if (v == value) return;
    HapticFeedback.selectionClick();
    onRate(v);
  }
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter(this.at, this.colour);

  final double at;
  final Color? colour;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final x = 12 + (size.width - 24) * at;
    final track = RRect.fromLTRBR(
      0,
      y - 4,
      size.width,
      y + 4,
      const Radius.circular(4),
    );
    canvas.drawRRect(track, Paint()..color = Tw.gray700);
    if (colour != null) {
      canvas
        ..save()
        ..clipRRect(track)
        ..drawRect(
          Rect.fromLTRB(0, 0, x, size.height),
          Paint()..color = colour!,
        )
        ..restore();
    }
    final c = colour ?? Tw.gray500;
    final centre = Offset(x, y);
    canvas
      ..drawCircle(centre, 14, Paint()..color = c)
      ..drawCircle(centre, 12, Paint()..color = Tw.gray900)
      ..drawCircle(centre, 9, Paint()..color = c);
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.at != at || old.colour != colour;
}
