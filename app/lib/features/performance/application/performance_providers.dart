import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/application/auth_providers.dart';
import '../data/performance.dart';

final performanceRepositoryProvider = Provider(
  (ref) => PerformanceRepository(ref.watch(apiProvider)),
);

/// An athlete's results over time, from what the coach has logged.
final performanceProvider = FutureProvider.family<Performance, String>((
  ref,
  name,
) async {
  final academy = ref.watch(sessionProvider.select((s) => s?.academyId));
  final coach = ref.watch(isCoachProvider);
  if (academy == null || name.isEmpty) return Performance(const {});
  return ref
      .read(performanceRepositoryProvider)
      .of(academy, name, coach: coach);
});

/// The whole team at once, or only the sport this coach looks after.
final teamPerformanceProvider = FutureProvider<TeamPerformance>((ref) async {
  final (academy, sport) = ref.watch(
    sessionProvider.select((s) => (s?.academyId, s?.coachSport ?? '')),
  );
  if (academy == null) return TeamPerformance(const {});
  final all = await ref.read(performanceRepositoryProvider).team(academy);
  if (sport.isEmpty) return all;
  final mine = sport.trim().toLowerCase();
  return TeamPerformance.of([
    for (final t in all.team)
      if (t.sport.trim().toLowerCase() == mine) t,
  ], all.measured);
});
