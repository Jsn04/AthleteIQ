import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../../auth/application/auth_providers.dart';
import '../data/athlete_repository.dart';

export '../../../core/utils/json.dart';

final athleteRepositoryProvider = Provider(
  (ref) => AthleteRepository(ref.watch(apiProvider)),
);

String? _academy(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.academyId));

/// One athlete's check-ins from the last thirty days, newest first.
final historyProvider = FutureProvider.family<List<Json>, String>((
  ref,
  name,
) async {
  final academy = _academy(ref);
  if (academy == null || name.isEmpty) return const [];
  return ref.read(athleteRepositoryProvider).history(academy, name);
});

/// The readiness score and the words that go with it. Null when the server
/// has none to give, which a page shows as a dash.
final insightProvider = FutureProvider.family<Json?, String>((ref, name) async {
  final academy = _academy(ref);
  if (academy == null || name.isEmpty) return null;
  try {
    return await ref.read(athleteRepositoryProvider).insight(academy, name);
  } on ApiException {
    return null;
  }
});

final riskProvider = FutureProvider.family<Json?, String>((ref, name) async {
  final academy = _academy(ref);
  if (academy == null || name.isEmpty) return null;
  try {
    return await ref.read(athleteRepositoryProvider).risk(academy, name);
  } on ApiException {
    return null;
  }
});

final injuriesProvider = FutureProvider.family<List<Json>, String>((
  ref,
  name,
) async {
  final academy = _academy(ref);
  if (academy == null || name.isEmpty) return const [];
  try {
    return await ref.read(athleteRepositoryProvider).injuries(academy, name);
  } on ApiException {
    return const [];
  }
});

/// The athlete's own record: age, sport and how to reach their parent.
final recordProvider = FutureProvider.family<Json?, String>((ref, name) async {
  final academy = _academy(ref);
  if (academy == null || name.isEmpty) return null;
  try {
    return await ref.read(athleteRepositoryProvider).record(academy, name);
  } on ApiException {
    return null;
  }
});

/// Whether today's vitals scan is in. Null when that could not be read.
final vitalsDoneProvider = FutureProvider.family<bool?, String>((
  ref,
  name,
) async {
  final academy = _academy(ref);
  if (academy == null || name.isEmpty) return null;
  try {
    return await ref.read(athleteRepositoryProvider).vitalsDone(academy, name);
  } on ApiException {
    return null;
  }
});

/// The weekly report for a named athlete.
final weeklyReportProvider = FutureProvider.autoDispose.family<Json, String>((
  ref,
  name,
) async {
  final academy = _academy(ref);
  if (academy == null) return const {};
  return ref.read(athleteRepositoryProvider).weeklyReport(academy, name);
});

/// Advice for home, asked for by a tap and kept until asked again.
class HomeRecovery extends Notifier<AsyncValue<Json?>> {
  @override
  AsyncValue<Json?> build() {
    ref.watch(sessionProvider.select((s) => (s?.academyId, s?.athleteName)));
    return const AsyncData(null);
  }

  Future<void> ask() async {
    final me = ref.read(sessionProvider);
    if (me == null || state.isLoading) return;
    state = const AsyncLoading();
    try {
      final got = await ref
          .read(athleteRepositoryProvider)
          .parentView(me.academyId, me.athleteName);
      state = AsyncData(got);
    } catch (_) {
      state = const AsyncData(null);
    }
  }
}

final homeRecoveryProvider = NotifierProvider<HomeRecovery, AsyncValue<Json?>>(
  HomeRecovery.new,
);

/// Asks again for everything a dashboard shows about one athlete.
void refreshAthlete(WidgetRef ref, String name) {
  ref
    ..invalidate(historyProvider(name))
    ..invalidate(insightProvider(name))
    ..invalidate(riskProvider(name))
    ..invalidate(injuriesProvider(name))
    ..invalidate(recordProvider(name));
}
