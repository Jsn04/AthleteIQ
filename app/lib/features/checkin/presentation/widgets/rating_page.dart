import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/widgets/motion.dart' show stillness;
import 'chips.dart';

/// One question with the whole screen to itself. It starts empty: a slider
/// that begins at 5 gets sent as 5 by anyone in a hurry. Earlier answers only
/// appear once this one is given, so they inform the athlete without steering
/// the answer.
class RatingPage extends StatelessWidget {
  const RatingPage({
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            m.ask,
            style: tx(29, Tw.ink, weight: bold, tracking: -.03, height: 1.2),
          ),
          const SizedBox(height: 26),
          Center(
            child: _Big(metric: m, value: rated),
          ),
          const SizedBox(height: 22),
          RatingSlider(metric: m, value: rated, onRate: onRate),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: Text(m.low, style: tx(13, Tw.gray500))),
              Text(m.high, style: tx(13, Tw.gray500)),
            ],
          ),
          const SizedBox(height: 26),
          AnimatedSwitcher(
            duration: Duration(milliseconds: stillness(context) ? 0 : 260),
            child: rated == null
                ? Text(
                    m.why,
                    key: const ValueKey('why'),
                    textAlign: TextAlign.center,
                    style: tx(14.5, Tw.gray400, height: 1.5),
                  )
                : _reading(m, rated),
          ),
          if (extra != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: DropIn(child: extra!),
            ),
        ],
      ),
    );
  }

  Widget _reading(Metric m, int rated) {
    final versus = past.compare(m, rated);
    return AppCard(
      key: const ValueKey('reading'),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  versus?.text ?? 'No usual to compare with yet',
                  style: tx(
                    15,
                    versus?.tone.colour ?? Tw.ink,
                    weight: semibold,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  versus == null
                      ? 'It shows after 3 check-ins'
                      : 'From your last 7 check-ins',
                  style: tx(13, Tw.gray500),
                ),
              ],
            ),
          ),
          if (past.before.isNotEmpty) ...[
            const SizedBox(width: 14),
            _Week(metric: m, before: past.before, value: rated),
          ],
        ],
      ),
    );
  }
}

/// The rating as a dial that fills, with the number and its word inside.
class _Big extends StatelessWidget {
  const _Big({required this.metric, required this.value});

  final Metric metric;
  final int? value;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: (v ?? 0) / 10),
      duration: Duration(milliseconds: stillness(context) ? 0 : 420),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => CustomPaint(
        painter: DialPainter(t, metric.track, Tw.gray700, 12),
        child: child,
      ),
      child: SizedBox.square(
        dimension: 204,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (v == null)
              MetricIcon(metric, size: 58)
            else
              AnimatedSwitcher(
                duration: Duration(milliseconds: stillness(context) ? 0 : 180),
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: ScaleTransition(
                    scale: a.drive(Tween(begin: .8, end: 1)),
                    child: child,
                  ),
                ),
                child: Text('$v', key: ValueKey(v), style: score(88, Tw.ink)),
              ),
            const SizedBox(height: 4),
            Text(
              v == null ? 'Slide to rate' : metric.wordFor(v),
              textAlign: TextAlign.center,
              style: tx(
                14.5,
                v == null ? Tw.gray500 : metric.colour,
                weight: semibold,
              ),
            ),
          ],
        ),
      ),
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
        height: 42,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, v) in bars.indexed)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : 4),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 9,
                  height: 4.2 * v,
                  decoration: BoxDecoration(
                    color: metric.track.withValues(
                      alpha: i == bars.length - 1 ? 1 : .32,
                    ),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A thick bar with ten stops, grey until it is used. It answers a tap or a
/// sideways drag, never a scroll that happens to start on it, because that
/// would fill in a rating nobody gave.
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

  static const _height = 58.0, _knob = 25.0;

  String _spoken(int v) {
    final to = v.clamp(1, 10);
    return '$to out of 10, ${metric.wordFor(to)}';
  }

  @override
  Widget build(BuildContext context) => Semantics(
    slider: true,
    label: metric.ask,
    value: value == null ? 'Not rated yet' : _spoken(value!),
    increasedValue: _spoken(value == null ? 5 : value! + 1),
    decreasedValue: _spoken(value == null ? 5 : value! - 1),
    onIncrease: () => _set(value == null ? 5 : value! + 1),
    onDecrease: () => _set(value == null ? 5 : value! - 1),
    child: LayoutBuilder(
      builder: (context, box) {
        const edge = _height / 2;
        void at(Offset p) =>
            _set(1 + ((p.dx - edge) / (box.maxWidth - edge * 2) * 9).round());
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => at(d.localPosition),
          onHorizontalDragStart: (d) => at(d.localPosition),
          onHorizontalDragUpdate: (d) => at(d.localPosition),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: (value ?? 5).toDouble()),
            duration: Duration(milliseconds: stillness(context) ? 0 : 160),
            curve: Curves.easeOut,
            builder: (context, v, _) => CustomPaint(
              size: Size(box.maxWidth, _height),
              painter: _SliderPainter(
                at: (v - 1) / 9,
                colour: value == null ? null : metric.track,
                track: Tw.gray850,
                stop: Tw.gray600,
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
  const _SliderPainter({
    required this.at,
    required this.colour,
    required this.track,
    required this.stop,
  });

  final double at;
  final Color? colour;
  final Color track;
  final Color stop;

  @override
  void paint(Canvas canvas, Size size) {
    final edge = size.height / 2;
    double x(double t) => edge + (size.width - edge * 2) * t;
    final centre = Offset(x(at), edge);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(edge)),
      Paint()..color = track,
    );
    if (colour case final c?) {
      final filled = Rect.fromLTRB(0, 0, centre.dx + edge, size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(filled, Radius.circular(edge)),
        Paint()
          ..shader = LinearGradient(colors: [c.withValues(alpha: .55), c])
              .createShader(filled),
      );
    }
    for (var i = 0; i < 10; i++) {
      final done = colour != null && i / 9 <= at;
      canvas.drawCircle(
        Offset(x(i / 9), edge),
        2.4,
        Paint()..color = done ? Colors.white.withValues(alpha: .5) : stop,
      );
    }
    canvas
      ..drawCircle(
        centre + const Offset(0, 2),
        RatingSlider._knob,
        Paint()
          ..color = const Color(0x40000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawCircle(centre, RatingSlider._knob, Paint()..color = Colors.white);
    // Two chevrons on the thumb say which way it goes.
    final arrow = Paint()
      ..color = colour ?? const Color(0xFF858C9F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final side in const [-1, 1]) {
      canvas.save();
      canvas.translate(centre.dx + side * 6, centre.dy);
      if (side < 0) canvas.rotate(math.pi);
      canvas
        ..drawPath(
          Path()
            ..moveTo(0, -5)
            ..lineTo(5, 0)
            ..lineTo(0, 5),
          arrow,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.at != at || old.colour != colour || old.track != track;
}
