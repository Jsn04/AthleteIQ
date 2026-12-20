import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/application/auth_providers.dart';
import '../data/checkin_repository.dart';

final checkinRepositoryProvider = Provider(
  (ref) => CheckinRepository(ref.watch(apiProvider)),
);

/// Whether the signed-in athlete has already answered today. Drives the
/// "You're done" state rather than letting them submit twice.
final doneTodayProvider = FutureProvider<bool>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null || session.athleteName.isEmpty) return false;
  try {
    return await ref
        .read(checkinRepositoryProvider)
        .doneToday(session.academyId, session.athleteName);
  } catch (_) {
    return false;
  }
});

/// Sends anything that was queued while the phone was offline. Runs once per
/// launch, says nothing unless it actually sent something.
final flushQueueProvider = FutureProvider<int>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return 0;
  try {
    return await ref.read(checkinRepositoryProvider).flush(session.academyId);
  } catch (_) {
    return 0;
  }
});
