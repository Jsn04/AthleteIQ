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
  /// A queued check-in is not a failure and is never reported as one: the
  /// athlete is done either way, and it goes out when the phone is back.
  Future<SubmitResult> submit(Checkin checkin, String academyId) async {
    final payload = checkin.toJson();
    // The academy goes with it, so a check-in cannot reach another academy
    // that signs in on this phone before it has been sent.
    final kept = {'academy_id': academyId, 'body': payload};

    if (!await _online()) {
      await OfflineQueue.add(kept);
      return SubmitResult.queued;
    }
    try {
      // The server can take a minute to wake. Giving up early would queue a
      // check-in that was in fact saved, and send it twice.
      await _api.post(
        '/wellness',
        payload,
        query: {'academy_id': academyId},
        timeout: const Duration(seconds: 90),
      );
      return SubmitResult.sent;
    } on ApiException catch (e) {
      // Only a phone with no way through keeps it for later. When the server
      // itself says no, the athlete is told, with their answers still there.
      if (e.statusCode != null) rethrow;
      await OfflineQueue.add(kept);
      return SubmitResult.queued;
    }
  }

  static bool _flushing = false;

  /// Sends anything waiting, oldest first. Silent either way.
  Future<int> flush(String academyId) async {
    if (_flushing) return 0;
    _flushing = true;
    var sent = 0;
    try {
      final waiting = await OfflineQueue.all();
      if (waiting.isEmpty || !await _online()) return 0;
      for (final item in waiting) {
        final body = item['body'] ?? item;
        try {
          await _api.post(
            '/wellness',
            body,
            query: {'academy_id': item['academy_id'] ?? academyId},
            timeout: const Duration(seconds: 90),
          );
          sent++;
        } on ApiException catch (e) {
          // Try again later, unless the server will never take this one.
          final code = e.statusCode ?? 0;
          // Somebody else's, or signed out: kept until that athlete is back.
          if (code == 401 || code == 403) {
            await OfflineQueue.add(item);
            await OfflineQueue.removeFirst();
            if (code == 401) return sent;
            continue;
          }
          final never = code >= 400 && code < 500 && code != 402 && code != 429;
          if (!never) return sent;
        }
        // Out of the queue as soon as it is dealt with, so a connection that
        // drops halfway never sends the same check-in twice.
        await OfflineQueue.removeFirst();
      }
      return sent;
    } finally {
      _flushing = false;
    }
  }
}
