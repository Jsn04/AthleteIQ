import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/web/web_kit.dart';
import '../../application/athlete_providers.dart';

/// What the athlete, coach and parent pages all say about one athlete.

/// Check-ins from the last seven days, which is what the website's pages
/// count, average and draw.
List<Json> lastWeek(List<Json> rows) {
  final from = DateTime.now().subtract(const Duration(days: 7));
  return [
    for (final r in rows)
      if (rowTime(r)?.isAfter(from) ?? false) r,
  ];
}

/// Oldest first, with the date as it is printed under the chart.
List<Json> chartRows(Iterable<Json> newestFirst) => [
  for (final r in newestFirst.toList().reversed)
    {...r, 'date': Fmt.date(rowTime(r))},
];

String averageOf(List<Json> rows, String key) {
  final vals = [
    for (final r in rows)
      if (r[key] is num) r[key] as num,
  ];
  if (vals.isEmpty) return '—';
  return (vals.reduce((a, b) => a + b) / vals.length).toStringAsFixed(1);
}

/// The server's words, or null when it has nothing to say yet.
String? said(Object? text) {
  final t = Fmt.prose(text);
  return t.isEmpty || t == 'No data yet' ? null : t;
}

const acwrInfo =
    'Acute:Chronic Workload Ratio. It compares your last 7 days of training load to your 28-day average, to flag injury risk from sudden spikes.';

Color acwrColour(num? v) => switch (v) {
  null || 0 => Tw.blue400,
  > 1.5 => Tw.rose400,
  > 1.3 => Tw.amber400,
  < 0.8 => Tw.amber400,
  _ => Tw.emerald400,
};

String acwrWord(num? v) => switch (v) {
  null || 0 => 'Building baseline, needs sessions from earlier weeks',
  > 1.5 => 'High risk',
  > 1.3 => 'Caution',
  < 0.8 => 'Undertraining',
  _ => 'Optimal',
};

/// Readiness, injury risk, training load ratio and days active.
List<Widget> headlineCards(Json? insight, Json? risk, int days) {
  final score = insight?['score'] as num?;
  final danger = risk?['injury_risk_score'] as num?;
  final acwr = risk?['acwr'] as num?;
  return [
    StatCard(
      label: 'Avg Readiness',
      value: score == null ? '—' : '$score/100',
      colour: Tw.emerald400,
    ),
    StatCard(
      label: 'Injury Risk',
      value: danger == null ? '—' : '$danger/100',
      colour: Tw.risk(risk?['risk_level'] as String?),
    ),
    StatCard(
      label: 'ACWR',
      value: acwr == null || acwr <= 0 ? '—' : acwr.toStringAsFixed(2),
      colour: acwrColour(acwr),
      subtitle: acwrWord(acwr),
      info: acwrInfo,
    ),
    StatCard(label: 'Active Days', value: days, colour: Colors.white),
  ];
}

class InjuryPrediction extends StatelessWidget {
  const InjuryPrediction(
    this.risk, {
    super.key,
    this.title = '🛡️ Injury Prediction',
    this.signals = false,
  });

  final Json? risk;
  final String title;

  /// The reasons behind the score, for the coach.
  final bool signals;

  @override
  Widget build(BuildContext context) {
    final level = risk?['risk_level'] as String?;
    final score = risk?['injury_risk_score'] as num?;
    final verdict = said(risk?['verdict']);
    return WebCard(
      border: Tw.riskKey(level) == 'red'
          ? Tw.rose500.withValues(alpha: .3)
          : Tw.gray700,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Label(title),
          const SizedBox(height: 12),
          if (risk == null)
            Text(
              'Analyzing training load...',
              style: tx(14, Tw.gray500, italic: true),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    level == null || level.isEmpty ? '—' : level.toUpperCase(),
                    style: tx(24, Tw.risk(level), weight: black),
                  ),
                ),
                if (score != null)
                  Text(
                    'SCORE: $score/100',
                    style: tx(10, Tw.gray500, weight: bold),
                  ),
              ],
            ),
            if (score != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: GrowBar(
                  value: score / 100,
                  colour: Tw.riskFill(level),
                  track: Tw.gray900,
                ),
              ),
            if (verdict != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  verdict,
                  style: tx(12, Tw.gray400, height: relaxed),
                ),
              ),
            if (risk!['deception_flag'] == true)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Tag(
                  '⚠️ Deception Warning',
                  colour: Tw.orange400,
                  radius: 4,
                  tracking: 0,
                  upper: false,
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                ),
              ),
            if (signals && risk!['signals'] is List) ..._reasons(),
          ],
        ],
      ),
    );
  }

  Iterable<Widget> _reasons() sync* {
    final all = [for (final s in risk!['signals'] as List) Fmt.prose(s)]
        .where((s) => s.isNotEmpty);
    if (all.isEmpty) return;
    yield const Padding(
      padding: EdgeInsets.only(top: 16),
      child: Label('Risk Signals', tracking: 0),
    );
    for (final s in all) {
      final personal = s.startsWith('Baseline alert');
      yield Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: personal
              ? Tw.indigo500.withValues(alpha: .1)
              : Tw.gray700.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: personal ? Tw.indigo500.withValues(alpha: .2) : Tw.gray700,
          ),
        ),
        child: Text(s, style: tx(12, personal ? Tw.indigo300 : Tw.gray400)),
      );
    }
  }
}

Color severityColour(Object? s) => switch (s) {
  'severe' => Tw.rose400,
  'moderate' => Tw.amber400,
  _ => Tw.emerald400,
};

Color statusColour(Object? s) => switch (s) {
  'active' => Tw.rose400,
  'recovering' => Tw.amber400,
  _ => Tw.emerald400,
};

String capital(Object? s) {
  final t = '${s ?? ''}';
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

class InjuryHistory extends StatelessWidget {
  const InjuryHistory(this.injuries, {super.key, this.action});

  final List<Json> injuries;

  /// Something to do with one injury, for the coach.
  final Widget Function(Json injury)? action;

  @override
  Widget build(BuildContext context) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('🩹 Injury History', size: 12),
        const SizedBox(height: 4),
        for (final i in injuries)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InjuryTile(i, action: action?.call(i)),
          ),
      ],
    ),
  );
}

class InjuryTile extends StatelessWidget {
  const InjuryTile(this.injury, {super.key, this.action});

  final Json injury;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final notes = '${injury['notes'] ?? ''}'.trim();
    return WebCard.inset(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${injury['body_part'] ?? ''}',
                      style: tx(14, Colors.white, weight: black),
                    ),
                    Label(
                      '${injury['injury_type'] ?? ''}',
                      weight: bold,
                      tracking: wider,
                    ),
                  ],
                ),
              ),
              Tag(
                '${injury['severity'] ?? ''}',
                colour: severityColour(injury['severity']),
                weight: black,
                tracking: 0,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${injury['date_occurred'] ?? ''}',
            style: tx(10, Tw.gray500, weight: bold),
          ),
          if (notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('"$notes"', style: tx(12, Tw.gray400, italic: true)),
            ),
          const SizedBox(height: 8),
          Row(children: [StatusTag(injury['status']), const Spacer(), ?action]),
        ],
      ),
    );
  }
}

class StatusTag extends StatelessWidget {
  const StatusTag(this.status, {super.key, this.size = 10});

  final Object? status;
  final double size;

  @override
  Widget build(BuildContext context) => Tag(
    capital(status),
    colour: statusColour(status),
    border: Colors.transparent,
    radius: 8,
    size: size,
    upper: false,
    tracking: 0,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
  );
}

/// The server could not be reached and there is nothing older to show.
class LoadFailed extends StatelessWidget {
  const LoadFailed({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => WebCard(
    padding: const EdgeInsets.all(32),
    child: Column(
      children: [
        Text(
          "Couldn't load this page",
          textAlign: TextAlign.center,
          style: tx(20, Colors.white, weight: black),
        ),
        const SizedBox(height: 8),
        Text(
          'Check your connection and try again. The first load of the day can take a minute.',
          textAlign: TextAlign.center,
          style: tx(14, Tw.gray400),
        ),
        const SizedBox(height: 20),
        WebButton(
          'Try Again',
          onTap: onRetry,
          fill: Tw.indigo600,
          size: 14,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ],
    ),
  );
}
