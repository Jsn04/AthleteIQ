import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/web/web_kit.dart';
import '../../application/athlete_providers.dart';
import 'athlete_cards.dart';

/// The parts of a person's own page that a sports academy and a gym share.

/// The ring, today's verdict and what the coach's assistant has to say.
class ReadinessCard extends StatelessWidget {
  const ReadinessCard(
    this.insight, {
    super.key,
    this.workload,
    this.says = 'Coach Says',
  });

  final Json insight;

  /// A line under the badge: the load ratio, or the last gym session.
  final String? workload;
  final String says;

  @override
  Widget build(BuildContext context) {
    final level = '${insight['risk'] ?? ''}';
    final message = said(insight['athlete_message']);
    return WebCard(
      border: Tw.riskFill(level).withValues(alpha: .3),
      child: Column(
        children: [
          Row(
            children: [
              WebRing(
                value: insight['score'] as num,
                colour: Tw.riskFill(level),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Figure(
                      insight['score'],
                      style: tx(24, Colors.white, weight: black, height: 1),
                    ),
                    const SizedBox(height: 2),
                    const Label('Ready', size: 9, weight: bold),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Label("Today's Status"),
                    const SizedBox(height: 8),
                    RiskBadge(level),
                    if (workload != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(workload!, style: tx(12, Tw.gray500)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (message != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: WebCard.inset(
                border: Tw.gray700,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Label('🤖 $says', colour: Tw.indigo400),
                    const SizedBox(height: 4),
                    Text(
                      '"$message"',
                      style: tx(14, Tw.gray300, italic: true, height: relaxed),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const _short = [
  ('EN', 'energy', Tw.blue400),
  ('SL', 'sleep', Tw.indigo400),
  ('SO', 'soreness', Tw.rose400),
  ('MO', 'mood', Tw.amber400),
];

class AveragesCard extends StatelessWidget {
  const AveragesCard(this.week, {super.key});

  final List<Json> week;

  @override
  Widget build(BuildContext context) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('7-Day Averages', size: 12),
        const SizedBox(height: 16),
        PairGrid(
          gap: 12,
          children: [
            for (final (_, key, colour) in _short)
              WebCard.inset(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Label(key),
                    const SizedBox(height: 4),
                    Figure(
                      averageOf(week, key),
                      style: tx(24, colour, weight: black),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class RecentCheckins extends StatelessWidget {
  const RecentCheckins(this.week, {super.key});

  final List<Json> week;

  @override
  Widget build(BuildContext context) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('Recent Check-ins', size: 12),
        const SizedBox(height: 4),
        for (final row in week.take(5))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: WebCard.inset(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Label(Fmt.date(rowTime(row))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final (label, key, colour) in _short)
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                '${row[key] ?? '—'}',
                                style: tx(16, colour, weight: black),
                              ),
                              Text(
                                label,
                                style: tx(9, Tw.gray500, weight: bold),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// What the academy has on file for this person.
Future<void> showProfile(
  BuildContext context, {
  required List<(String, Object?)> rows,
  required VoidCallback onEdit,
}) => showWebModal<void>(
  context,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const ModalHeader('My Profile'),
      for (final (label, value) in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: WebCard.inset(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Label(label),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${value ?? ''}'.isEmpty ? '—' : '$value',
                    textAlign: TextAlign.right,
                    style: tx(14, Colors.white, weight: bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      WebButton(
        'Edit Profile',
        onTap: () {
          Navigator.of(context).pop();
          onEdit();
        },
        fill: Tw.indigo600,
        size: 14,
        wide: true,
        padding: const EdgeInsets.symmetric(vertical: 10),
      ),
    ],
  ),
);
