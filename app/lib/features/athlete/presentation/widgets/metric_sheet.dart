import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/trend_chart.dart';
import '../../../../core/utils/json.dart';
import 'athlete_cards.dart';

/// One rating on its own: the latest answer, how it compares, and the last
/// week as a line to slide along. [rows] are check-ins, newest first.
Future<void> showMetric(BuildContext context, Metric m, List<Json> rows) =>
    showSheet<void>(context, builder: (_) => _MetricSheet(m, rows));

class _MetricSheet extends StatelessWidget {
  const _MetricSheet(this.metric, this.rows);

  final Metric metric;
  final List<Json> rows;

  @override
  Widget build(BuildContext context) {
    final given = [
      for (final r in rows)
        if (r[metric.key] is num) r,
    ];
    final now = (given.firstOrNull?[metric.key] as num?)?.round();
    final before = [
      for (final r in given.skip(1).take(7)) r[metric.key] as num,
    ];
    final gap = now == null || before.length < 3
        ? null
        : now - before.reduce((a, b) => a + b) / before.length;
    final better = gap != null && (metric.highIsBad ? gap < 0 : gap > 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(metric.label, sub: metric.why),
        Row(
          children: [
            MetricIcon(metric, size: 34),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    now == null ? 'No answer yet' : metric.wordFor(now),
                    style: tx(19, Tw.ink, weight: bold, height: 1.3),
                  ),
                  if (gap != null)
                    Text(
                      gap.abs() < 1
                          ? 'About the same as usual'
                          : '${gap > 0 ? 'Higher' : 'Lower'} than usual',
                      style: tx(
                        14,
                        gap.abs() < 1
                            ? Tw.gray500
                            : better
                            ? Tw.emerald400
                            : Tw.amber400,
                        weight: semibold,
                      ),
                    ),
                ],
              ),
            ),
            Figure(now ?? '–', style: score(52, Tw.ink)),
          ],
        ),
        const SizedBox(height: 20),
        if (given.length > 1) ...[
          TrendChart(
            rows: chartRows(given.take(7)),
            series: [
              Series(
                metric.label,
                metric.key,
                metric.track,
                width: 3,
                filled: true,
              ),
            ],
            height: 190,
            legend: false,
          ),
          const SizedBox(height: 10),
          Text(
            'Slide along the line to see each day',
            textAlign: TextAlign.center,
            style: tx(13, Tw.gray500),
          ),
        ] else
          Text(
            'One more check-in and the line starts here.',
            style: tx(14, Tw.gray500),
          ),
      ],
    );
  }
}
