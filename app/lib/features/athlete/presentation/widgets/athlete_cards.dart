import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/ui/kit.dart';
import '../../application/athlete_providers.dart';
import '../../data/term_meaning.dart';
import '../../data/verdict.dart';

export '../../data/verdict.dart';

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

/// On how many different days they checked in. Twice in a day is one day.
int daysWith(List<Json> rows) => {
  for (final r in rows)
    if (rowTime(r) case final at?) (at.year, at.month, at.day),
}.length;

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
  if (vals.isEmpty) return '–';
  return (vals.reduce((a, b) => a + b) / vals.length).toStringAsFixed(1);
}

const acwrInfo =
    'The last 7 days of training against the last 28, known as ACWR. A sudden jump is when injuries tend to happen.';

Color acwrColour(num? v) => switch (v) {
  null || 0 => Tw.blue400,
  > 1.5 => Tw.rose400,
  > 1.3 => Tw.amber400,
  < 0.8 => Tw.amber400,
  _ => Tw.emerald400,
};

String acwrWord(num? v) => switch (v) {
  null || 0 => 'Needs a few weeks of sessions',
  > 1.5 => 'Climbing too fast',
  > 1.3 => 'Climbing quickly',
  < 0.8 => 'Lighter than usual',
  _ => 'In a good range',
};

/// Readiness, injury risk, training load ratio and days active.
List<Widget> headlineCards(Json? insight, Json? risk, int days) {
  final score = readinessOf(insight);
  final danger = risk?['injury_risk_score'] as num?;
  final acwr = risk?['acwr'] as num?;
  return [
    StatCard(
      label: 'Ready to train',
      value: score ?? '–',
      colour: Tw.risk(readyLevel(score), none: Tw.gray500),
      sub: 'Out of 100, higher is better',
    ),
    StatCard(
      label: 'Injury risk',
      value: danger ?? '–',
      colour: Tw.risk(risk?['risk_level'] as String?, none: Tw.gray500),
      sub: 'Out of 100, lower is better',
    ),
    StatCard(
      label: 'Training load',
      value: acwr == null || acwr <= 0 ? '–' : acwr.toStringAsFixed(2),
      colour: acwrColour(acwr),
      sub: loadMeaning(acwr) ?? acwrWord(acwr),
      info: acwrInfo,
    ),
    StatCard(
      label: 'Active days',
      value: days,
      sub: 'Check-ins in the last 7 days',
    ),
  ];
}

/// What the assistant saw in the answers, and what to do about it.
class AdviceCard extends StatelessWidget {
  const AdviceCard(this.noticed, this.todo, {super.key});

  final String? noticed;
  final String? todo;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('What we noticed', size: 12, icon: Icons.insights_rounded),
        const Gap(8),
        Text(
          noticed ?? 'This fills in after the first check-in.',
          style: tx(15.5, noticed == null ? Tw.gray500 : Tw.ink, height: 1.5),
        ),
        if (todo != null) ...[
          const Gap(14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: Tw.indigo500.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'What to do today',
                  style: tx(13, Tw.indigo400, weight: semibold),
                ),
                const Gap(3),
                Text(todo!, style: tx(15.5, Tw.ink, height: 1.45)),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class InjuryPrediction extends StatelessWidget {
  const InjuryPrediction(
    this.risk, {
    super.key,
    this.title = 'Injury risk',
    this.signals = false,
  });

  final Json? risk;
  final String title;

  /// The reasons behind the score, for the coach.
  final bool signals;

  @override
  Widget build(BuildContext context) {
    final level = risk?['risk_level'] as String?;
    final value = risk?['injury_risk_score'] as num?;
    final verdict = said(risk?['verdict']);
    final word = switch (Tw.riskKey(level)) {
      'green' => 'Low',
      'yellow' => 'Moderate',
      'red' => 'High',
      _ => 'Not known yet',
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Label(title, size: 12, icon: Icons.health_and_safety_outlined),
          const SizedBox(height: 14),
          if (risk == null)
            Text('Looking at the training load', style: tx(14, Tw.gray500))
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    word,
                    style: tx(
                      24,
                      Tw.risk(level, none: Tw.gray400),
                      weight: bold,
                      tracking: tight,
                      height: 1.15,
                    ),
                  ),
                ),
                if (value != null)
                  Text.rich(
                    TextSpan(
                      text: '$value',
                      children: [
                        TextSpan(
                          text: ' /100',
                          style: tx(13, Tw.gray500, height: 1),
                        ),
                      ],
                    ),
                    style: score(30, Tw.ink),
                  ),
              ],
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: GrowBar(value: value / 100, colour: Tw.riskFill(level)),
              ),
            if (riskMeaning(Tw.riskKey(level)) case final meaning?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  meaning,
                  style: tx(14.5, Tw.ink, weight: semibold, height: 1.4),
                ),
              ),
            if (verdict != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(verdict, style: tx(14, Tw.gray400, height: 1.55)),
              ),
            if (risk!['deception_flag'] == true)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Tag(
                  "Effort and energy don't match",
                  colour: Tw.orange400,
                  icon: Icons.warning_amber_rounded,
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
      padding: EdgeInsets.only(top: 18, bottom: 4),
      child: Label('What it is based on'),
    );
    for (final s in all) {
      // Against their own normal, not everybody's.
      final personal = s.startsWith('Baseline alert');
      yield Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                personal ? Icons.person_rounded : Icons.trending_up_rounded,
                size: 17,
                color: personal ? Tw.indigo400 : Tw.gray500,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: SignalText(s)),
          ],
        ),
      );
    }
  }
}

/// A reason behind the risk, with what it means under it.
class SignalText extends StatelessWidget {
  const SignalText(this.signal, {super.key});

  final String signal;

  @override
  Widget build(BuildContext context) {
    final meaning = signalMeaning(signal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(signal, style: tx(13.5, Tw.gray300, height: 1.45)),
        if (meaning != null)
          Text(meaning, style: tx(13, Tw.gray500, height: 1.45)),
      ],
    );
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
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
    child: Column(
      children: [
        for (final (n, i) in injuries.indexed) ...[
          if (n > 0) Divider(height: 1, color: Tw.gray700),
          InjuryTile(i, action: action?.call(i)),
        ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${injury['body_part'] ?? ''}'
                  '${'${injury['injury_type'] ?? ''}'.isEmpty ? '' : ', ${'${injury['injury_type']}'.toLowerCase()}'}',
                  style: tx(15, Tw.ink, weight: semibold, height: 1.35),
                ),
              ),
              const SizedBox(width: 10),
              StatusTag(injury['status']),
            ],
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              text: capital(injury['severity']),
              style: tx(
                13,
                severityColour(injury['severity']),
                weight: semibold,
              ),
              children: [
                TextSpan(
                  text: '  ·  ${Fmt.fullDate(injury['date_occurred'])}',
                  style: tx(13, Tw.gray500),
                ),
              ],
            ),
          ),
          if (notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(notes, style: tx(13.5, Tw.gray400, height: 1.5)),
            ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 10), child: action),
        ],
      ),
    );
  }
}

class StatusTag extends StatelessWidget {
  const StatusTag(this.status, {super.key});

  final Object? status;

  @override
  Widget build(BuildContext context) =>
      Tag(capital(status), colour: statusColour(status));
}

/// The server could not be reached and there is nothing older to show.
class LoadFailed extends StatelessWidget {
  const LoadFailed({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Empty(
    icon: Icons.cloud_off_rounded,
    colour: Tw.amber500,
    title: "Couldn't load this page",
    text: 'Check your connection and try again. The first load of the day can take a minute.',
    action: 'Try again',
    onTap: onRetry,
  );
}
