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
