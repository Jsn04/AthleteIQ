import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/application/auth_providers.dart';
import '../data/checkin_repository.dart';

final checkinRepositoryProvider = Provider(
  (ref) => CheckinRepository(ref.watch(apiProvider)),
);

/// Sends anything that was queued while the phone was offline. Runs at
/// launch and again whenever the phone finds its way back to the server.
final flushQueueProvider = FutureProvider<int>((ref) async {
  final session = ref.watch(sessionProvider);
  ref.watch(reachabilityProvider);
  if (session == null) return 0;
  try {
    return await ref.read(checkinRepositoryProvider).flush(session.academyId);
  } catch (_) {
    return 0;
  }
});
