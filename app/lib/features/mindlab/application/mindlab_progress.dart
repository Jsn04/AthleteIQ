import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One finished MindLab session, kept on this phone only.
class MindSession {
  const MindSession({
    required this.at,
    required this.exerciseId,
    required this.seconds,
    this.mood,
  });

  final DateTime at;
  final String exerciseId;
  final int seconds;

  /// How the athlete felt afterwards, 1 (tense) to 5 (calm), if they said.
  final int? mood;

  MindSession withMood(int m) =>
      MindSession(at: at, exerciseId: exerciseId, seconds: seconds, mood: m);

  Map<String, Object?> toJson() => {
    'at': at.millisecondsSinceEpoch,
    'id': exerciseId,
    's': seconds,
    'mood': ?mood,
  };

  static MindSession? fromJson(Object? j) {
    if (j is! Map) return null;
    final at = j['at'], id = j['id'], s = j['s'], mood = j['mood'];
    if (at is! int || id is! String || s is! int) return null;
    return MindSession(
      at: DateTime.fromMillisecondsSinceEpoch(at),
      exerciseId: id,
      seconds: s,
      mood: mood is int && mood >= 1 && mood <= 5 ? mood : null,
    );
  }
}

/// What the MindLab header shows: the streak, this week's minutes and the
/// number of sessions.
class MindStats {
  const MindStats({
    this.streak = 0,
    this.minutesThisWeek = 0,
    this.sessions = 0,
    this.doneToday = false,
  });

  /// Days in a row with at least one session, up to today (or yesterday,
  /// so the streak isn't lost before today's session).
  final int streak;
  final int minutesThisWeek;
  final int sessions;
  final bool doneToday;

  static MindStats from(List<MindSession> all, DateTime now) {
    DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
    final today = day(now);
    final days = {for (final s in all) day(s.at)};
    var streak = 0;
    var d = days.contains(today)
        ? today
        : today.subtract(const Duration(days: 1));
    while (days.contains(d)) {
      streak++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    // The week starts on Monday.
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final seconds = all
        .where((s) => !s.at.isBefore(weekStart))
        .fold<int>(0, (sum, s) => sum + s.seconds);
    return MindStats(
      streak: streak,
      minutesThisWeek: (seconds / 60).round(),
      sessions: all.length,
      doneToday: days.contains(today),
    );
  }
}

/// The finished sessions, saved on the phone (nothing leaves it).
class MindProgress extends ChangeNotifier {
  MindProgress({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const _key = 'mindlab_sessions';
  static const _keep = 300;

  final DateTime Function() _clock;
  List<MindSession> _sessions = const [];
  bool _loaded = false;

  List<MindSession> get sessions => _sessions;
  MindStats get stats => MindStats.from(_sessions, _clock());

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      final list = raw == null ? const [] : jsonDecode(raw) as List;
      _sessions = [for (final j in list) ?MindSession.fromJson(j)];
      notifyListeners();
    } catch (_) {}
  }

  /// Records a finished session and returns it (to add a mood later).
  Future<MindSession> add(String exerciseId, int seconds) async {
    final s = MindSession(
      at: _clock(),
      exerciseId: exerciseId,
      seconds: seconds,
    );
    _sessions = [..._sessions, s];
    if (_sessions.length > _keep) {
      _sessions = _sessions.sublist(_sessions.length - _keep);
    }
    notifyListeners();
    await _save();
    return s;
  }

  /// Notes how the athlete felt after [session].
  Future<void> setMood(MindSession session, int mood) async {
    _sessions = [
      for (final s in _sessions)
        s.at == session.at && s.exerciseId == session.exerciseId
            ? s.withMood(mood)
            : s,
    ];
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        _key,
        jsonEncode([for (final s in _sessions) s.toJson()]),
      );
    } catch (_) {}
  }
}
