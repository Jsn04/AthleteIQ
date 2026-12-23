import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/motion.dart';

/// The colours the website's check-in uses for its four sliders. The
/// readiness charts keep the app's own metric colours; these only drive the
/// check-in so the two surfaces read as the same page.
const kCheckinColours = {
  'energy': Color(0xFF3B82F6),
  'sleep': Color(0xFFA855F7),
  'soreness': Color(0xFFEF4444),
  'mood': Color(0xFFEAB308),
};

const _gray400 = Color(0xFF9CA3AF);
const _gray600 = Color(0xFF4B5563);
const _gray700 = Color(0xFF374151);
const _gray800 = Color(0xFF1F2937);

/// One check-in question: a label and the number up top, a 1-10 slider that
/// snaps to whole steps, and Low / High under it.
class MetricSliderCard extends StatelessWidget {
  const MetricSliderCard({
    super.key,
    required this.metric,
    required this.value,
    required this.onChanged,
  });

  final Metric metric;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colour = kCheckinColours[metric.key] ?? metric.colour;
    final still = stillness(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: _gray800.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gray700.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${metric.label} level',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(
                          13,
                          weight: FontWeight.w600,
                          color: _gray400,
                        ).copyWith(letterSpacing: 0.6),
                      ),
                      // The anchor word keeps two athletes' sixes
                      // comparable; quiet, and beside the label rather than
                      // under the number so the card stays short.
                      Text(
                        metric.wordFor(value),
                        style: AppType.body(12, color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$value',
                        style: AppType.body(
                          26,
                          weight: FontWeight.w800,
                          color: colour,
                        ),
                      ),
                      TextSpan(
                        text: '/10',
                        style: AppType.body(
                          14,
                          weight: FontWeight.w700,
                          color: _gray600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 6,
                activeTrackColor: colour,
                inactiveTrackColor: _gray800,
                thumbColor: colour,
                overlayColor: colour.withValues(alpha: 0.16),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                thumbShape: _CheckinThumb(colour: colour, animate: !still),
                trackShape: const RoundedRectSliderTrackShape(),
                tickMarkShape: SliderTickMarkShape.noTickMark,
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                value: value.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                label: '$value',
                semanticFormatterCallback: (v) =>
                    '${metric.label} level ${v.round()} of 10, '
                    '${metric.wordFor(v.round())}',
                onChanged: (v) {
                  final next = v.round();
                  if (next == value) return;
                  HapticFeedback.selectionClick();
                  onChanged(next);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final word in const ['LOW', 'HIGH'])
                    Text(
                      word,
                      style: AppType.body(
                        10,
                        weight: FontWeight.w700,
                        color: _gray600,
                      ).copyWith(letterSpacing: 1.2),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 16 px thumb in the metric colour with a dark 2 px ring, which grows to
/// 1.12 while it is held. [animate] is off under "Remove animations".
class _CheckinThumb extends SliderComponentShape {
  const _CheckinThumb({required this.colour, required this.animate});

  final Color colour;
  final bool animate;

  static const _radius = 8.0;
  static const _ring = Color(0xFF0F1523);

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(_radius * 1.12);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final grow = animate ? activationAnimation.value : 0.0;
    final r = _radius * (1 + 0.12 * grow);
    final canvas = context.canvas;
    canvas.drawCircle(center, r, Paint()..color = _ring);
    canvas.drawCircle(center, math.max(r - 2, 0), Paint()..color = colour);
  }
}
