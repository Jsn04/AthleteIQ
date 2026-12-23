import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/utils/format.dart';
import '../../application/athlete_providers.dart';
import 'athlete_cards.dart';

/// The parts of a person's own pages that a sports academy and a gym share.

class AveragesCard extends StatelessWidget {
  const AveragesCard(this.rows, {super.key, this.days = 7});

  final List<Json> rows;
  final int days;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Label('Your $days-day average', size: 12),
        const SizedBox(height: 18),
        for (final (i, m) in Metric.all.indexed) ...[
          if (i > 0) const SizedBox(height: 16),
          _line(m),
        ],
      ],
    ),
  );

  Widget _line(Metric m) {
    final average = averageOf(rows, m.key);
    return Row(
      children: [
        MetricIcon(m),
        const SizedBox(width: 12),
        SizedBox(
          width: 74,
          child: Text(
            m.label,
            style: tx(14, Tw.gray300, weight: FontWeight.w500),
          ),
        ),
        Expanded(
          child: GrowBar(
            value: (double.tryParse(average) ?? 0) / 10,
            colour: m.track,
          ),
        ),
        SizedBox(
          width: 46,
          child: Align(
            alignment: Alignment.centerRight,
            child: Figure(average, style: score(23, Tw.ink)),
          ),
        ),
      ],
    );
  }
}

/// The last few check-ins, one row each.
class RecentCheckins extends StatelessWidget {
  const RecentCheckins(this.rows, {super.key, this.most = 5});

  final List<Json> rows;
  final int most;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Column(
      children: [
        for (final (i, row) in rows.take(most).indexed) ...[
          if (i > 0) Divider(height: 1, color: Tw.gray700),
          CheckinRow(row),
        ],
      ],
    ),
  );
}

/// One day's four answers, and what was written with them.
class CheckinRow extends StatelessWidget {
  const CheckinRow(this.row, {super.key});

  final Json row;

  @override
  Widget build(BuildContext context) {
    final note = '${row['notes'] ?? ''}'.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  Fmt.ago(rowTime(row)),
                  style: tx(14, Tw.ink, weight: semibold),
                ),
              ),
              for (final m in Metric.all)
                Semantics(
                  label: '${m.label} ${row[m.key] ?? 'not given'}',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: Row(
                      children: [
                        MetricIcon(m, size: 14),
                        const SizedBox(width: 5),
                        SizedBox(
                          width: 17,
                          child: Text(
                            '${row[m.key] ?? '–'}',
                            style: score(18, Tw.ink),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(note, style: tx(13, Tw.gray400, height: 1.45)),
            ),
        ],
      ),
    );
  }
}
