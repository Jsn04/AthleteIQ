import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/ui/tw.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/data/verdict.dart';
import '../../auth/application/auth_providers.dart';
import '../data/squad_repository.dart';

final squadRepositoryProvider = Provider(
  (ref) => SquadRepository(ref.watch(apiProvider)),
);

String _academy(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.academyId)) ?? '';

final rosterProvider = FutureProvider<List<Json>>((ref) async {
  final id = _academy(ref);
  return id.isEmpty ? [] : ref.read(squadRepositoryProvider).athletes(id);
});

/// Who this coach looks after: one sport, or everybody.
final squadProvider = Provider<List<Json>>((ref) {
  final all = ref.watch(rosterProvider).value ?? const [];
  final mine = norm(ref.watch(sessionProvider.select((s) => s?.coachSport)));
  if (mine.isEmpty) return all;
  return [
    for (final a in all)
      if (norm(a['sport']) == mine) a,
  ];
});

final todayProvider = FutureProvider<List<Json>>((ref) async {
  final id = _academy(ref);
  return id.isEmpty ? [] : ref.read(squadRepositoryProvider).today(id);
});

/// Today's check-in for each athlete, by [norm] name. A gym's trainer rows
/// sit in the same table and are not check-ins.
final checkinsProvider = Provider<Map<String, Json>>((ref) {
  final out = <String, Json>{};
  for (final c in ref.watch(todayProvider).value ?? const <Json>[]) {
    if (c['logged_by'] == null) {
      out.putIfAbsent(norm(c['athlete_name']), () => c);
    }
  }
  return out;
});

final gymSessionsProvider = FutureProvider<List<Json>>((ref) async {
  final id = _academy(ref);
  return id.isEmpty ? [] : ref.read(squadRepositoryProvider).gymSessions(id);
});

/// Present or absent today, by [norm] name.
class AttendanceToday extends AsyncNotifier<Map<String, String>> {
  @override
  Future<Map<String, String>> build() async {
    final id = _academy(ref);
    if (id.isEmpty) return const {};
    return ref.read(squadRepositoryProvider).attendanceToday(id);
  }

  Future<void> mark(String name, String status) async {
    final id = ref.read(sessionProvider)?.academyId;
    if (id == null) return;
    await ref.read(squadRepositoryProvider).mark(id, name, status);
    state = AsyncData({...?state.value, norm(name): status});
  }
}

final attendanceProvider =
    AsyncNotifierProvider<AttendanceToday, Map<String, String>>(
      AttendanceToday.new,
    );

/// The squad members marked present, which is who a session is logged for.
final presentProvider = Provider<List<Json>>((ref) {
  final marks = ref.watch(attendanceProvider).value ?? const {};
  return [
    for (final a in ref.watch(squadProvider))
      if (marks[norm(a['name'])] == 'present') a,
  ];
});

final sessionStatusProvider = FutureProvider<Json?>((ref) async {
  final id = _academy(ref);
  return id.isEmpty
      ? null
      : ref.read(squadRepositoryProvider).sessionStatus(id);
});

final attendanceLogProvider = FutureProvider.family<List<Json>, String>((
  ref,
  name,
) async {
  final id = _academy(ref);
  return id.isEmpty
      ? []
      : ref.read(squadRepositoryProvider).attendance(id, name);
});

final trainingLogsProvider = FutureProvider.family<List<Json>, String>((
  ref,
  name,
) async {
  final id = _academy(ref);
  return id.isEmpty
      ? []
      : ref.read(squadRepositoryProvider).trainingLogs(id, name);
});

/// The worse of what the readiness score and the injury risk say.
String worstRisk(Json? insight, Json? risk) {
  final both = {
    readyLevel(readinessOf(insight)),
    Tw.riskKey(risk?['risk_level'] as String?),
  };
  for (final level in const ['red', 'yellow', 'green']) {
    if (both.contains(level)) return level;
  }
  return 'unknown';
}

/// The verdict for one athlete, as it arrives.
final verdictProvider = Provider.family<String, String>(
  (ref, name) => worstRisk(
    ref.watch(insightProvider(name)).value,
    ref.watch(riskProvider(name)).value,
  ),
);

/// Sports whose analytics have been opened since this coach signed in.
class UnlockedSports extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    ref.watch(sessionProvider.select((s) => (s?.academyId, s?.role)));
    return const {};
  }

  void open(String sport) => state = {...state, norm(sport)};
  void lock(String sport) => state = {...state}..remove(norm(sport));
}

final unlockedSportsProvider = NotifierProvider<UnlockedSports, Set<String>>(
  UnlockedSports.new,
);

/// Whether the coach has already been asked when the squad trains, this time
/// round.
class AskedSessionTime extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(sessionProvider.select((s) => (s?.academyId, s?.role)));
    return false;
  }

  void done() => state = true;
}

final askedSessionTimeProvider = NotifierProvider<AskedSessionTime, bool>(
  AskedSessionTime.new,
);

/// Asks again for everything a coach's page shows. The AI answers are left
/// alone: they only change when somebody checks in.
void refreshSquad(WidgetRef ref) {
  ref
    ..invalidate(rosterProvider)
    ..invalidate(todayProvider)
    ..invalidate(attendanceProvider)
    ..invalidate(sessionStatusProvider)
    ..invalidate(gymSessionsProvider);
}

void refreshVerdicts(WidgetRef ref) {
  ref
    ..invalidate(insightProvider)
    ..invalidate(riskProvider);
}
