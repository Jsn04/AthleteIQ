import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/application/auth_providers.dart';
import '../data/gym_repository.dart';
import '../data/gym_session.dart';

final gymRepositoryProvider = Provider(
  (ref) => GymRepository(ref.watch(apiProvider)),
);

/// Every trainer-logged session for this gym, newest first.
final gymSessionsProvider = FutureProvider<List<GymSession>>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null || !session.isGym) return const [];
  return ref.read(gymRepositoryProvider).sessions(session.academyId);
});

/// The most recent session per member, by lower-cased name, so a row can
/// show what they last did without scanning the whole list each build.
final lastSessionProvider = Provider<Map<String, GymSession>>((ref) {
  final all = ref.watch(gymSessionsProvider).value ?? const <GymSession>[];
  final out = <String, GymSession>{};
  // The list is already newest-first, so the first one seen per name wins.
  for (final s in all) {
    out.putIfAbsent(s.memberName.trim().toLowerCase(), () => s);
  }
  return out;
});

/// How many sessions the trainers have logged today.
final sessionsTodayProvider = Provider<int>(
  (ref) => (ref.watch(gymSessionsProvider).value ?? const <GymSession>[])
      .where((s) => s.isToday)
      .length,
);

/// Who is marked present or absent today, by lower-cased name.
final attendanceProvider = FutureProvider<Map<String, String>>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return const {};
  return ref.read(gymRepositoryProvider).attendanceToday(session.academyId);
});

/// Members marked absent today, for the floor's third stat.
final absentTodayProvider = Provider<int>(
  (ref) => (ref.watch(attendanceProvider).value ?? const <String, String>{})
      .values
      .where((s) => s == 'absent')
      .length,
);
