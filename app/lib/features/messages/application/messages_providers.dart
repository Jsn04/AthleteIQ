import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/application/auth_providers.dart';
import '../data/messages_repository.dart';

final messagesRepositoryProvider = Provider(
  (ref) => MessagesRepository(ref.watch(apiProvider)),
);

/// The coach's inbox.
final threadsProvider = FutureProvider<List<Thread>>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null || !session.isCoach) return const [];
  try {
    return await ref
        .read(messagesRepositoryProvider)
        .threads(session.academyId);
  } catch (_) {
    return const [];
  }
});

/// One conversation. The athlete side has exactly one of these — their own.
final threadProvider = FutureProvider.family<List<Message>, String>((
  ref,
  name,
) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return const [];
  return ref.read(messagesRepositoryProvider).thread(session.academyId, name);
});

/// The badge on the Inbox tab.
final unreadCountProvider = Provider<int>((ref) {
  final session = ref.watch(sessionProvider);
  if (session == null) return 0;
  if (session.isCoach) {
    final threads = ref.watch(threadsProvider).value ?? const [];
    return threads.fold<int>(0, (sum, t) => sum + t.unread);
  }
  final mine = ref.watch(threadProvider(session.athleteName)).value ?? const [];
  return mine.where((m) => m.fromCoach && !m.read).length;
});
