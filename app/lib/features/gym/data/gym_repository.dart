import '../../../core/network/api_client.dart';
import 'gym_session.dart';

/// Reads and writes the trainer-logged side of a gym.
class GymRepository {
  GymRepository(this.api);

  final ApiClient api;

  /// Every session this gym's trainers have logged, newest first.
  ///
  /// All-time rather than today, so a member's last session still shows on
  /// a day nobody has logged anything.
  Future<List<GymSession>> sessions(String academyId) async {
    final body = await api.get(
      '/wellness/all',
      query: {'academy_id': academyId},
    );
    final rows = body is Map ? body['checkins'] : body;
    if (rows is! List) return const [];

    final list = rows.map(GymSession.parse).nonNulls.toList()
      ..sort((a, b) {
        final x = a.loggedAt, y = b.loggedAt;
        if (x == null || y == null) return 0;
        return y.compareTo(x);
      });
    return list;
  }

  /// Record a session against a member.
  ///
  /// Posts to /wellness with logged_by: 'trainer', which is what the gym
  /// dashboard on the website reads. The old app path wrote a cut-down row
  /// to /wellness/training-log, so nothing logged here showed up there.
  Future<void> logSession({
    required String academyId,
    required String memberName,
    required List<String> muscleGroups,
    required List<String> workoutTypes,
    required int durationMinutes,
    required String intensity,
    required String progression,
    required String goalProgress,
    String notes = '',
  }) async {
    final clean = notes.trim();
    await api.post(
      '/wellness',
      {
        'athlete_name': memberName,
        'muscle_groups': muscleGroups,
        'workout_type': workoutTypes.join(', '),
        'session_duration': durationMinutes,
        'intensity': intensity,
        'progression': progression,
        'goal_progress': goalProgress,
        'notes': clean.isEmpty ? null : clean,
        'logged_by': 'trainer',
      },
      query: {'academy_id': academyId},
    );
  }

  /// Who has been marked present or absent today, by lower-cased name.
  Future<Map<String, String>> attendanceToday(String academyId) async {
    final rows = await api.get(
      '/attendance/today',
      query: {'academy_id': academyId},
    );
    if (rows is! List) return const {};
    return {
      for (final row in rows.whereType<Map>())
        (row['athlete_name'] ?? '').toString().trim().toLowerCase():
            (row['status'] ?? '').toString(),
    };
  }

  /// Mark a member present or absent for today.
  Future<void> mark({
    required String academyId,
    required String memberName,
    required String status,
  }) async {
    // academy_id goes in the body: POST /attendance reads it from the
    // payload, not the query string, and a query param writes a row with a
    // null academy that nothing ever reads back.
    await api.post('/attendance', {
      'academy_id': academyId,
      'athlete_name': memberName,
      'status': status,
      'date': DateTime.now().toIso8601String().substring(0, 10),
    });
  }
}
