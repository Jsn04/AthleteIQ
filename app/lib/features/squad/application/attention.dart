import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/tw.dart';
import '../../../core/utils/format.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/data/plain_words.dart';
import '../../athlete/data/term_meaning.dart';
import '../../athlete/data/verdict.dart';
import 'squad_providers.dart';

/// Somebody the coach should look at before training, and why.
typedef Attention = ({
  Json athlete,

  /// red or yellow.
  String level,

  /// The number that put them here, such as "Injury risk 78".
  String cause,
  String reason,
  String advice,
});

/// Why [athlete] needs a look, or null when they do not.
Attention? attentionFor(Json athlete, Json? insight, Json? risk, Json? today) {
  final ready = readinessOf(insight);
  final danger = risk?['injury_risk_score'] as num?;
  final injury = Tw.riskKey(risk?['risk_level'] as String?);
  final rest = readyLevel(ready);
  final hurt = injury == 'red' || injury == 'yellow';
  if (!hurt && rest != 'red' && rest != 'yellow') return null;
  // Whichever is worse is what put them here; a tie goes to the injury risk.
  final byInjury = injury == 'red' || (hurt && rest != 'red');
  final name = Fmt.firstName('${athlete['name'] ?? ''}');
  final load = risk?['acwr'] as num?;
  return (
    athlete: athlete,
    level: injury == 'red' || rest == 'red' ? 'red' : 'yellow',
    cause: byInjury
        ? 'Injury risk ${danger ?? ''}'.trim()
        : 'Ready to train: $ready/100',
    reason: today == null
        ? 'No check-in today. This is from earlier answers.'
        : weakSpots(today, who: name) ??
              (load != null && load > 1.3 ? loadMeaning(load) : null) ??
              (byInjury ? riskMeaning(injury)! : '${readyMeaning(rest)}.'),
    advice:
        adviceFor(insight, risk, today, coach: true) ??
        'Ask how they feel before training.',
  );
}

/// Everybody who needs a look, the most pressing first.
final attentionProvider = Provider<List<Attention>>((ref) {
  final checkins = ref.watch(checkinsProvider);
  final rows = <(Attention, num, num)>[];
  for (final a in ref.watch(squadProvider)) {
    final name = '${a['name']}';
    final insight = ref.watch(insightProvider(name)).value;
    final risk = ref.watch(riskProvider(name)).value;
    final one = attentionFor(a, insight, risk, checkins[norm(name)]);
    if (one == null) continue;
    rows.add((
      one,
      risk?['injury_risk_score'] as num? ?? 0,
      readinessOf(insight) ?? 100,
    ));
  }
  int rank((Attention, num, num) r) => r.$1.level == 'red' ? 0 : 1;
  rows.sort((a, b) {
    final level = rank(a).compareTo(rank(b));
    if (level != 0) return level;
    // How far each is from fine, counting both numbers.
    return (b.$2 - b.$3).compareTo(a.$2 - a.$3);
  });
  return [for (final r in rows) r.$1];
});

/// What each athlete should do today, from their scores. Anybody who has not
/// checked in is in none of the first three.
typedef DayPlan = ({
  List<Json> train,
  List<Json> easier,
  List<Json> rest,
  List<Json> waiting,
});

final dayPlanProvider = Provider<DayPlan>((ref) {
  final checkins = ref.watch(checkinsProvider);
  final DayPlan plan = (train: [], easier: [], rest: [], waiting: []);
  for (final a in ref.watch(squadProvider)) {
    final name = '${a['name']}';
    final level = adviceLevel(
      readyLevel(readinessOf(ref.watch(insightProvider(name)).value)),
      ref.watch(riskProvider(name)).value?['risk_level'] as String?,
    );
    (!checkins.containsKey(norm(name))
            ? plan.waiting
            : switch (level) {
                'green' => plan.train,
                'yellow' => plan.easier,
                'red' => plan.rest,
                _ => plan.waiting,
              })
        .add(a);
  }
  return plan;
});
