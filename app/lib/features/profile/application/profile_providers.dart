import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';
import '../../auth/application/auth_providers.dart';
import '../data/profile_repository.dart';

final profileRepositoryProvider = Provider(
  (ref) => ProfileRepository(ref.watch(apiProvider)),
);

typedef PhotoKey = ({Object id, String at});

/// The key for an athlete's photo, or null while they have none. It carries
/// the time of the last change, so a new photo is a new key.
PhotoKey? photoKey(Json? athlete) {
  final id = athlete?['id'], at = athlete?['photo_at'];
  return id == null || at == null ? null : (id: id as Object, at: '$at');
}

final photoProvider = FutureProvider.family<Uint8List?, PhotoKey>((
  ref,
  key,
) async {
  final academy = ref.watch(sessionProvider.select((s) => s?.academyId));
  if (academy == null) return null;
  try {
    return await ref.read(profileRepositoryProvider).photo(academy, key.id);
  } catch (_) {
    // Initials do the job.
    return null;
  }
});
