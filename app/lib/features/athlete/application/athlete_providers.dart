import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/format.dart';
import '../../auth/application/auth_providers.dart';
import '../data/athlete_repository.dart';

final athleteRepositoryProvider = Provider(
  (ref) => AthleteRepository(ref.watch(apiProvider)),
);

/// How the signed-in athlete is doing: readiness, risk and the week's
/// check-ins, in one object so the dashboard has a single loading state.
class MyStatus {
  const MyStatus({
    required this.insights,
    required this.risk,
    required this.history,
  });

  final Map<String, dynamic> insights;
  final Map<String, dynamic> risk;
  final List<Map<String, dynamic>> history;

  int? get readiness => (insights['score'] as num?)?.round();
  bool get baselineActive => insights['baseline_active'] == true;
  String get summary => Fmt.prose(insights['insight'] ?? insights['summary']);

  /// How many days of check-ins the athlete has. Shown while the model is
  /// still learning their normal, so a thin score is not read as a verdict.
  int get daysIn => history.length;

  String get riskLevel => (risk['risk_level'] ?? 'unknown').toString();
  double? get acwr => (risk['acwr'] as num?)?.toDouble();

  /// The most recent check-in that is not today's, for "how today compares".
  Map<String, dynamic>? get previous {
    final now = DateTime.now();
    for (final row in history) {
      final d = DateTime.tryParse(
        (row['created_at'] ?? row['date'] ?? '').toString(),
      )?.toLocal();
      if (d == null) continue;
      final isToday =
          d.year == now.year && d.month == now.month && d.day == now.day;
      if (!isToday && row['energy'] != null) return row;
    }
    return null;
  }

  /// Today's answers, if they have already checked in.
  Map<String, dynamic>? get today {
    if (history.isEmpty) return null;
    final first = history.first;
    final d = DateTime.tryParse(
      (first['created_at'] ?? first['date'] ?? '').toString(),
    )?.toLocal();
    if (d == null) return null;
    final now = DateTime.now();
    final same = d.year == now.year && d.month == now.month && d.day == now.day;
    return same ? first : null;
  }
}

final myStatusProvider = FutureProvider<MyStatus>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null || session.athleteName.isEmpty) {
    throw ApiException('Not signed in as an athlete.');
  }
  final raw = await ref
      .read(athleteRepositoryProvider)
      .status(session.academyId, session.athleteName);
  return MyStatus(
    insights: raw['insights'] as Map<String, dynamic>,
    risk: raw['risk'] as Map<String, dynamic>,
    history: raw['history'] as List<Map<String, dynamic>>,
  );
});

final myInjuriesProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final session = ref.watch(sessionProvider);
  if (session == null || session.athleteName.isEmpty) return const [];
  try {
    return await ref
        .read(athleteRepositoryProvider)
        .injuries(session.academyId, session.athleteName);
  } catch (_) {
    return const [];
  }
});

/// The weekly report for a named athlete — the athlete's own, or one the
/// coach is looking at.
final weeklyReportProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, name) async {
      final session = ref.watch(sessionProvider);
      if (session == null) return const {};
      return ref
          .read(athleteRepositoryProvider)
          .weeklyReport(session.academyId, name);
    });

final parentViewProvider = FutureProvider.family<Map<String, dynamic>, String>((
  ref,
  name,
) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return const {};
  return ref
      .read(athleteRepositoryProvider)
      .parentView(session.academyId, name);
});
