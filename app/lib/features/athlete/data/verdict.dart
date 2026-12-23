import '../../../core/ui/tw.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import 'plain_words.dart';

// How an athlete stands today. Everything here comes from the scores, never
// from a colour the assistant wrote, which can change from one answer to the
// next for the same numbers.

/// The server's words, or null when it has nothing to say yet.
String? said(Object? text) {
  final t = Fmt.prose(text);
  return t.isEmpty || t == 'No data yet' ? null : t;
}

/// Readiness as it was worked out. The other `score` was once repeated by the
/// assistant, sometimes wrongly.
num? readinessOf(Json? insight) =>
    ((insight?['metrics'] as Map?)?['readiness'] ?? insight?['score']) as num?;

/// What a readiness score means, the same for the athlete and the coach. The
/// coach is alerted below 60, so 60 is where ready begins.
String readyLevel(num? score) => switch (score) {
  null => 'unknown',
  >= 60 => 'green',
  >= 45 => 'yellow',
  _ => 'red',
};

/// How careful to be: the readiness [level], or a step more careful when the
/// injury risk is high.
String adviceLevel(String? level, String? injury) {
  final l = Tw.riskKey(level);
  if (Tw.riskKey(injury) != 'red') return l;
  return l == 'green' ? 'yellow' : 'red';
}

/// The one thing to do today: the assistant's advice, unless a high injury
/// risk calls for more care than it was told about.
String? adviceFor(Json? insight, Json? risk, Json? row, {bool coach = false}) {
  final value = readinessOf(insight);
  if (value == null) return null;
  final ready = readyLevel(value);
  final level = adviceLevel(ready, risk?['risk_level'] as String?);
  final words = said(insight?[coach ? 'coach_advice' : 'athlete_advice']);
  return level == ready && words != null
      ? words
      : plainAdvice(row, level, coach: coach);
}
