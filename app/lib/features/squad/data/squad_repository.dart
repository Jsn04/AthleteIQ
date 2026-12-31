import '../../../core/network/api_client.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';

/// Everything the coach's side reads and writes about a squad.
class SquadRepository {
  SquadRepository(this.api);

  final ApiClient api;

  Map<String, dynamic> _in(String academyId) => {'academy_id': academyId};

  Future<List<Json>> athletes(String academyId) async =>
      rowsOf(await api.get('/athletes', query: _in(academyId)));

  /// Today's check-ins, for the whole academy.
  Future<List<Json>> today(String academyId) async =>
      rowsOf(await api.get('/wellness', query: _in(academyId)), 'checkins');

  /// Every session a gym's trainers have logged, newest first. All-time, so
  /// a member's last session still shows on a day nobody has logged one.
  Future<List<Json>> gymSessions(String academyId) async =>
      rowsOf(
          await api.get('/wellness/all', query: _in(academyId)),
          'checkins',
        ).where((c) => c['logged_by'] == 'trainer').toList()
        ..sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));

  Future<void> add(
    String academyId, {
    required String name,
    required String sport,
    int? age,
  }) => api.post('/athletes', {
    'name': name,
    'sport': sport,
    'age': age,
  }, query: _in(academyId));

  Future<void> remove(String academyId, Object id) =>
      api.delete('/athletes/$id', query: _in(academyId));

  // ── attendance ────────────────────────────────────────────────────────

  /// Present or absent today, by [norm] name.
  Future<Map<String, String>> attendanceToday(String academyId) async => {
    for (final row in rowsOf(
      await api.get('/attendance/today', query: _in(academyId)),
    ))
      norm(row['athlete_name']): '${row['status'] ?? ''}',
  };

  Future<List<Json>> attendance(String academyId, String name) async => rowsOf(
    await api.get(
      '/attendance/${Uri.encodeComponent(name)}',
      query: _in(academyId),
    ),
  );

  /// The academy goes in the body: the endpoint reads it from there, and a
  /// row without one is never read back.
  Future<void> mark(String academyId, String name, String status) =>
      api.post('/attendance', {
        'academy_id': academyId,
        'athlete_name': name,
        'status': status,
        'date': todayIso(),
      });

  // ── sessions ──────────────────────────────────────────────────────────

  /// Whether today's session is logged, and how loudly to ask for it.
  Future<Json?> sessionStatus(String academyId) async {
    final r = await api.get('/wellness/session-status', query: _in(academyId));
    return r is Json ? r : null;
  }

  Future<void> saveSessionTime(String academyId, Map<String, String> window) =>
      api.post('/wellness/session-time', window, query: _in(academyId));

  /// One session for the whole squad, one row per athlete.
  Future<void> logSession(
    String academyId, {
    required int minutes,
    required List<Json> logs,
  }) => api.post('/wellness/bulk-training-log', {
    'duration': minutes,
    'logs': logs,
  }, query: _in(academyId));

  /// A gym session goes in beside the member's check-ins, marked as the
  /// trainer's, which is where the website reads it.
  Future<void> logGymSession(String academyId, Json session) => api.post(
    '/wellness',
    {...session, 'logged_by': 'trainer'},
    query: _in(academyId),
  );

  /// Sessions logged for one athlete, newest first.
  Future<List<Json>> trainingLogs(String academyId, String name) async =>
      rowsOf(
        await api.get(
          '/wellness/training-log/${Uri.encodeComponent(name)}',
          query: _in(academyId),
        ),
        'logs',
      )..sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));

  /// A plan from the model. It can take most of a minute to write one.
  Future<Json> plan(String academyId, Json input) async {
    final r = await api.post('/session-planner/generate', {
      'coach_id': 'coach_$academyId',
      'academy_id': academyId,
      'coach_input': input,
    }, timeout: const Duration(seconds: 90));
    return r is Json ? r : const {};
  }

  /// A week of skating and off-skate sessions from our own drills.
  Future<Json> planWeek(String academyId, Json input) async {
    final r = await api.post('/session-planner/week', {
      'coach_id': 'coach_$academyId',
      'academy_id': academyId,
      'coach_input': input,
    });
    return r is Json ? r : const {};
  }

  /// Another drill for the same part of a session. [used] stay out of it.
  Future<Json> swapDrill(Json drill, String level, List<String> used) async {
    final r = await api.post('/session-planner/swap', {
      'lesson': drill['lesson'] ?? drill['training'],
      'level': level,
      'minutes': drill['duration_min'],
      'used': used,
    });
    return r is Json ? r : const {};
  }

  // ── injuries ──────────────────────────────────────────────────────────

  Future<void> logInjury(String academyId, String name, Json injury) =>
      api.post('/injuries', {
        ...injury,
        'athlete_name': name,
        'academy_id': academyId,
      });

  /// The notes go back with the status, or the server would clear them.
  Future<void> setInjuryStatus(Json injury, String status) => api.patch(
    '/injuries/${injury['id']}',
    {'status': status, 'notes': injury['notes']},
  );

  /// Drops what the server has remembered about one athlete, so the next
  /// answer is worked out again.
  Future<void> forget(String academyId, String name) => api.delete(
    '/ai/cache/${Uri.encodeComponent(name)}',
    query: _in(academyId),
  );
}
