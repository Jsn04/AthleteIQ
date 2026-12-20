import 'package:connectivity_plus/connectivity_plus.dart';

import '../../../core/network/api_client.dart';
import 'checkin.dart';
import 'offline_queue.dart';

/// What happened to a check-in the athlete just submitted.
enum SubmitResult { sent, queued }

class CheckinRepository {
  CheckinRepository(this._api);

  final ApiClient _api;

  Future<bool> _online() async {
    final r = await Connectivity().checkConnectivity();
    return !r.contains(ConnectivityResult.none);
  }

  /// Sends a check-in, or keeps it if the phone cannot reach the backend.
  ///
  /// A queued check-in is not a failure and is never reported as one — the
  /// athlete is done either way, and the flush happens on the next launch.
  Future<SubmitResult> submit(Checkin checkin, String academyId) async {
    final payload = checkin.toJson();

    if (!await _online()) {
      await OfflineQueue.add(payload);
      return SubmitResult.queued;
    }
    try {
      await _api.post('/wellness', payload, query: {'academy_id': academyId});
      return SubmitResult.sent;
    } on ApiException catch (e) {
      // A lapsed plan is the academy's problem to fix, not something to hide
      // in a queue that will never drain.
      if (e.isPaymentRequired) rethrow;
      await OfflineQueue.add(payload);
      return SubmitResult.queued;
    }
  }

  /// Sends anything waiting. Called on launch; silent either way.
  Future<int> flush(String academyId) async {
    final waiting = await OfflineQueue.all();
    if (waiting.isEmpty) return 0;
    if (!await _online()) return 0;
    var sent = 0;
    for (final payload in waiting) {
      try {
        await _api.post('/wellness', payload, query: {'academy_id': academyId});
        sent++;
      } catch (_) {
        return sent; // Leave the rest for next time.
      }
    }
    await OfflineQueue.clear();
    return sent;
  }

  /// Has this athlete already answered today?
  Future<bool> doneToday(String academyId, String name) async {
    final res = await _api.get('/wellness', query: {'academy_id': academyId});
    if (res is! List) return false;
    final me = name.trim().toLowerCase();
    return res.whereType<Map>().any(
      (c) => (c['athlete_name'] ?? '').toString().trim().toLowerCase() == me,
    );
  }
}
