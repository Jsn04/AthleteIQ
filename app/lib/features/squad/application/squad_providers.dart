import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/application/auth_providers.dart';
import '../data/drill.dart';
import '../data/squad_member.dart';
import '../data/squad_repository.dart';

final squadRepositoryProvider = Provider(
  (ref) => SquadRepository(ref.watch(apiProvider)),
);

/// The squad with readiness and risk attached. A stream, not a future: the
/// roster lands in a second and the scores take as long as they take, and a
/// coach should not be looking at placeholders for either.
final squadProvider = StreamProvider<List<SquadMember>>((ref) {
  final session = ref.watch(sessionProvider);
  if (session == null) return Stream.value(const <SquadMember>[]);
  return ref.read(squadRepositoryProvider).squad(session.academyId);
});

/// How the squad splits across the four verdicts, for the header card.
///
/// `waiting` counts athletes whose scores have not come back yet. They are
/// kept apart from `none` on purpose: "we have not read this yet" and "there
/// is nothing to read" are different facts and only one of them is a problem
/// the coach can do something about.
final squadSplitProvider =
    Provider<
      ({
        int ready,
        int manage,
        int hold,
        int none,
        int waiting,
        int checkedIn,
        int total,
        int average,
      })
    >((ref) {
      final members = ref.watch(squadProvider).value ?? const [];
      var ready = 0, manage = 0, hold = 0, none = 0, waiting = 0;
      var checkedIn = 0, sum = 0, scored = 0;
      for (final m in members) {
        if (m.checkedInToday) checkedIn++;
        if (!m.scored) {
          waiting++;
          continue;
        }
        final s = m.readiness;
        if (s == null) {
          none++;
          continue;
        }
        sum += s;
        scored++;
        if (s >= 70) {
          ready++;
        } else if (s >= 45) {
          manage++;
        } else {
          hold++;
        }
      }
      return (
        ready: ready,
        manage: manage,
        hold: hold,
        none: none,
        waiting: waiting,
        checkedIn: checkedIn,
        total: members.length,
        average: scored == 0 ? 0 : (sum / scored).round(),
      );
    });

/// The athletes a coach should look at before training: real risk, or a
/// readiness score low enough to change the plan. Capped at three — a list
/// of twelve "urgent" athletes is a list of none.
final flaggedProvider = Provider<List<SquadMember>>((ref) {
  final members = ref.watch(squadProvider).value ?? const [];
  return members
      .where(
        (m) =>
            m.riskLevel.toLowerCase() == 'high' ||
            (m.readiness != null && m.readiness! < 45),
      )
      .take(3)
      .toList();
});

/// Every sport represented in the squad, for the filter screen.
final sportsProvider = Provider<List<String>>((ref) {
  final members = ref.watch(squadProvider).value ?? const [];
  final set = {
    for (final m in members)
      if (m.sport.isNotEmpty) m.sport,
  };
  return set.toList()..sort();
});

/// One athlete's full picture, fetched when their profile opens.
class AthleteDetail {
  const AthleteDetail({
    required this.risk,
    required this.insights,
    required this.history,
    required this.logs,
    required this.injuries,
  });

  final Map<String, dynamic> risk;
  final Map<String, dynamic> insights;
  final List<Map<String, dynamic>> history;
  final List<Map<String, dynamic>> logs;
  final List<Map<String, dynamic>> injuries;

  int? get readiness => (insights['score'] as num?)?.round();
  String get riskLevel => (risk['risk_level'] ?? 'unknown').toString();
  int? get riskScore => (risk['injury_risk_score'] as num?)?.round();
  double? get acwr => (risk['acwr'] as num?)?.toDouble();
  String get verdict => (risk['verdict'] ?? '').toString();
  bool get deceptionFlag => risk['deception_flag'] == true;

  /// The reasons the model gives, if it gave any.
  List<String> get signals {
    final raw = risk['signals'] ?? risk['reasons'] ?? risk['drivers'];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    return const [];
  }

  String get summary =>
      (insights['insight'] ?? insights['summary'] ?? '').toString();

  /// What the model read in the athlete's own words on their most recent
  /// check-in. Coach-facing only — an athlete who knows their note is being
  /// read stops writing honestly, which is the whole value of the note.
  Map<String, dynamic>? get noteAnalysis {
    for (final row in history) {
      final a = row['text_analysis'];
      if (a is Map<String, dynamic> && a.isNotEmpty) return a;
    }
    return null;
  }
}

final athleteDetailProvider = FutureProvider.family<AthleteDetail, String>((
  ref,
  name,
) async {
  final session = ref.watch(sessionProvider);
  if (session == null) throw ApiException('Not signed in.');
  final repo = ref.read(squadRepositoryProvider);
  final id = session.academyId;

  final results = await Future.wait([
    repo.injuryRisk(id, name).catchError((_) => <String, dynamic>{}),
    repo.insights(id, name).catchError((_) => <String, dynamic>{}),
    repo.checkinHistory(id, name).catchError((_) => <Map<String, dynamic>>[]),
    repo.trainingLogs(id, name).catchError((_) => <Map<String, dynamic>>[]),
    repo.injuries(id, name).catchError((_) => <Map<String, dynamic>>[]),
  ]);

  return AthleteDetail(
    risk: results[0] as Map<String, dynamic>,
    insights: results[1] as Map<String, dynamic>,
    history: results[2] as List<Map<String, dynamic>>,
    logs: results[3] as List<Map<String, dynamic>>,
    injuries: results[4] as List<Map<String, dynamic>>,
  );
});

final drillsProvider = FutureProvider.family<List<Drill>, String>((
  ref,
  name,
) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return const [];
  return ref.read(squadRepositoryProvider).drills(session.academyId, name);
});
