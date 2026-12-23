import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Check-ins taken while the phone had no network.
///
/// An athlete answering at 6am on a ground with no signal has done their
/// part; the app says so and sends it the moment it can. Losing that answer
/// would quietly corrupt their baseline.
class OfflineQueue {
  OfflineQueue._();

  static const _key = 'queued_checkins';

  static Future<void> add(Map<String, dynamic> payload) async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(_key) ?? [];
    list.add(jsonEncode(payload));
    await p.setStringList(_key, list);
  }

  static Future<List<Map<String, dynamic>>> all() async {
    final p = await SharedPreferences.getInstance();
    return [
      for (final s in p.getStringList(_key) ?? [])
        if (jsonDecode(s) case final Map<String, dynamic> m) m,
    ];
  }

  static Future<int> get length async =>
      (await SharedPreferences.getInstance()).getStringList(_key)?.length ?? 0;

  /// Takes the oldest one out, once it has been dealt with.
  static Future<void> removeFirst() async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(_key) ?? [];
    if (list.isNotEmpty) await p.setStringList(_key, list.sublist(1));
  }

  static Future<void> clear() async =>
      (await SharedPreferences.getInstance()).remove(_key);
}
