import 'dart:convert';
import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

/// An athlete's own profile: making it, changing it, and its photo.
class ProfileRepository {
  ProfileRepository(this._api);

  final ApiClient _api;

  /// A new athlete in an academy that is already signed in on this phone.
  Future<Json> join(String academyId, Json profile) async {
    try {
      final r = await _api.post(
        '/athletes/join',
        profile,
        query: {'academy_id': academyId},
      );
      return Json.from(r as Map);
    } on ApiException catch (e) {
      // A server from before profiles has no such address.
      if (e.isMissing || e.statusCode == 405) {
        throw ApiException(
          "Your academy's server can't take new profiles yet. Ask your coach to add you.",
        );
      }
      rethrow;
    }
  }

  Future<void> save(String academyId, Object id, Json changes) =>
      _api.patch('/athletes/$id', changes, query: {'academy_id': academyId});

  /// Throws with the server's words when [current] is not right.
  Future<void> changePassword(
    String academyId,
    String name, {
    required String current,
    required String next,
  }) => _api.post('/auth/athlete-password', {
    'academy_id': academyId,
    'athlete_name': name,
    'current_password': current,
    'new_password': next,
  });

  /// A temporary password for an athlete who forgot theirs, once the
  /// academy's own password has been checked.
  Future<String> resetPassword(
    String academyId,
    Object id,
    String academyPassword,
  ) async {
    final r = await _api.post('/auth/athlete-reset', {
      'academy_id': academyId,
      'athlete_id': '$id',
      'academy_password': academyPassword,
    });
    return '${(r as Map)['password']}';
  }

  Future<Uint8List?> photo(String academyId, Object id) async {
    final r = await _api.get(
      '/athletes/$id/photo',
      query: {'academy_id': academyId},
    );
    final text = r is Map ? '${r['image'] ?? ''}' : '';
    return text.isEmpty ? null : base64Decode(text);
  }

  /// [pass] is for somebody who has only just joined and is not in yet.
  Future<void> savePhoto(
    String academyId,
    Object id,
    Uint8List jpeg, {
    String? pass,
  }) => _api.post(
    '/athletes/$id/photo',
    {'image': base64Encode(jpeg)},
    query: {'academy_id': academyId},
    pass: pass,
  );
}
