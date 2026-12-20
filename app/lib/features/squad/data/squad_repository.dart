import '../../../core/network/api_client.dart';
import 'drill.dart';
import 'squad_member.dart';

/// Everything the staff side reads and writes about a squad.
class SquadRepository {
  SquadRepository(this.api);

  final ApiClient api;

  /// The roster, today's check-ins, and the two AI scores per athlete.
  ///
  /// This is a stream because the scores are slow: two requests per athlete,
  /// and a squad can be sixty strong. Waiting for all of them before drawing
  /// anything leaves a coach staring at placeholders for a minute. So the
  /// roster goes out as soon as it lands and each batch of scores updates
  /// the list in place.
  ///
  /// Batches rather than all at once because six dozen sockets at the same
  /// moment is how a cheap phone drops the lot. A failure on any one leaves
  /// that athlete without a score instead of emptying the screen.
  Stream<List<SquadMember>> squad(String academyId) async* {
    final q = {'academy_id': academyId};

    final roster = await api.get('/athletes', query: q);
    if (roster is! List) {
      yield const [];
      return;
    }

    var members = roster
        .whereType<Map<String, dynamic>>()
        .map(SquadMember.fromJson)
        .where((m) => m.name.isNotEmpty)
        .toList();

    try {
      final today = await api.get('/wellness', query: q);
      if (today is List) {
        final done = today
            .whereType<Map>()
            .map(
              (c) => (c['athlete_name'] ?? '').toString().trim().toLowerCase(),
            )
            .toSet();
        members = [
          for (final m in members)
            m.copyWith(
              checkedInToday: done.contains(m.name.trim().toLowerCase()),
            ),
        ];
      }
    } catch (_) {
      // Not knowing who has checked in is survivable. An empty screen is not.
    }

    // Names first, in the order the roster came back. The coach can already
    // search, tap through and add somebody while the scores arrive.
    yield List.of(members);

    final enriched = <SquadMember>[];
    for (var i = 0; i < members.length; i += 8) {
      final slice = members.skip(i).take(8);
      enriched.addAll(
        await Future.wait(slice.map((m) => _withScores(m, academyId))),
      );
      // Scored so far, then whoever is still waiting.
      yield _ordered([...enriched, ...members.skip(enriched.length)]);
    }
  }

  /// Whoever the coach should look at first: real risk, then low readiness,
  /// then everyone else. Athletes with no data sink to the bottom — they
  /// need a different action, not a closer look.
  List<SquadMember> _ordered(List<SquadMember> list) {
    final out = List.of(list)
      ..sort((a, b) {
        if (a.scored != b.scored) return a.scored ? -1 : 1;
        if (a.hasData != b.hasData) return a.hasData ? -1 : 1;
        final r = riskRank(a.riskLevel).compareTo(riskRank(b.riskLevel));
        if (r != 0) return r;
        return (a.readiness ?? 101).compareTo(b.readiness ?? 101);
      });
    return out;
  }

  Future<SquadMember> _withScores(SquadMember m, String academyId) async {
    final q = {'academy_id': academyId};
    final name = Uri.encodeComponent(m.name);

    int? readiness;
    var baselineActive = false;
    try {
      final i = await api.get('/ai/insights/$name', query: q);
      if (i is Map) {
        readiness = (i['score'] as num?)?.round();
        baselineActive = i['baseline_active'] == true;
      }
    } catch (_) {}

    try {
      final r = await api.get('/ai/injury-risk/$name', query: q);
      if (r is Map) {
        return m.copyWith(
          scored: true,
          readiness: readiness,
          baselineActive: baselineActive,
          riskScore: (r['injury_risk_score'] as num?)?.round(),
          riskLevel: (r['risk_level'] ?? 'unknown').toString(),
          acwr: (r['acwr'] as num?)?.toDouble(),
          verdict: (r['verdict'] ?? '').toString(),
          // Absent on an older backend; 'ok' keeps that case behaving as
          // it did, and the sentence check still catches a rate limit.
          verdictStatus: (r['verdict_status'] ?? 'ok').toString(),
          deceptionFlag: r['deception_flag'] == true,
        );
      }
    } catch (_) {}

    return m.copyWith(
      scored: true,
      readiness: readiness,
      baselineActive: baselineActive,
    );
  }

  Future<void> addAthlete({
    required String academyId,
    required String name,
    required String sport,
  }) => api.post(
    '/athletes',
    {'name': name.trim(), 'sport': sport.trim()},
    query: {'academy_id': academyId},
  );

  Future<void> removeAthlete(String academyId, String athleteId) =>
      api.delete('/athletes/$athleteId', query: {'academy_id': academyId});

  Future<void> renameAthlete({
    required String academyId,
    required String athleteId,
    String? name,
    String? sport,
    String? parentEmail,
  }) => api.patch(
    '/athletes/$athleteId',
    {
      if (name != null) 'name': name.trim(),
      if (sport != null) 'sport': sport.trim(),
      if (parentEmail != null) 'parent_email': parentEmail.trim(),
    },
    query: {'academy_id': academyId},
  );

  /// One row per athlete in a single request. A coach logs the whole squad's
  /// session at once, not one athlete at a time.
  Future<int> bulkLog({
    required String academyId,
    required List<Map<String, dynamic>> logs,
  }) async {
    final res = await api.post(
      '/wellness/bulk-training-log',
      {'logs': logs},
      query: {'academy_id': academyId},
    );
    return res is Map
        ? (res['count'] as num?)?.toInt() ?? logs.length
        : logs.length;
  }

  Future<List<Map<String, dynamic>>> checkinHistory(
    String academyId,
    String name,
  ) async => _list('/wellness/history/${Uri.encodeComponent(name)}', academyId);

  Future<List<Map<String, dynamic>>> trainingLogs(
    String academyId,
    String name,
  ) async =>
      _list('/wellness/training-log/${Uri.encodeComponent(name)}', academyId);

  Future<List<Map<String, dynamic>>> injuries(
    String academyId,
    String name,
  ) async => _list('/injuries/${Uri.encodeComponent(name)}', academyId);

  Future<void> logInjury({
    required String academyId,
    required String name,
    required String bodyPart,
    required String severity,
    String notes = '',
  }) => api.post(
    '/injuries',
    {
      'athlete_name': name,
      'body_part': bodyPart,
      'severity': severity,
      'notes': notes,
    },
    query: {'academy_id': academyId},
  );

  Future<Map<String, dynamic>> injuryRisk(String academyId, String name) async {
    final res = await api.get(
      '/ai/injury-risk/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    return res is Map ? Map<String, dynamic>.from(res) : const {};
  }

  Future<Map<String, dynamic>> insights(String academyId, String name) async {
    final res = await api.get(
      '/ai/insights/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    return res is Map ? Map<String, dynamic>.from(res) : const {};
  }

  Future<Map<String, dynamic>> squadInsights(String academyId) async {
    final res = await api.get(
      '/ai/squad-insights',
      query: {'academy_id': academyId},
    );
    return res is Map ? Map<String, dynamic>.from(res) : const {};
  }

  Future<List<Drill>> drills(String academyId, String name) async {
    final res = await api.get(
      '/ai/drills/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    final list = res is Map ? res['drills'] : res;
    if (list is! List) return const [];
    return list.map(Drill.parse).nonNulls.toList();
  }

  Future<List<Map<String, dynamic>>> _list(
    String path,
    String academyId,
  ) async {
    final res = await api.get(path, query: {'academy_id': academyId});
    // Some endpoints wrap their rows ({"history": [...]}); unwrap rather
    // than treat the wrapper as "no data".
    final rows = res is Map ? (res['history'] ?? res['checkins']) : res;
    return rows is List
        ? rows.whereType<Map<String, dynamic>>().toList()
        : const [];
  }
}
