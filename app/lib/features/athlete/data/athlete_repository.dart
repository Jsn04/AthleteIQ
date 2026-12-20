import '../../../core/network/api_client.dart';

/// What one athlete can see about themselves.
class AthleteRepository {
  AthleteRepository(this.api);

  final ApiClient api;

  Future<Map<String, dynamic>> status(String academyId, String name) async {
    final q = {'academy_id': academyId};
    final n = Uri.encodeComponent(name);

    Map<String, dynamic> insights = {};
    Map<String, dynamic> risk = {};
    var history = <Map<String, dynamic>>[];

    try {
      final r = await api.get('/ai/insights/$n', query: q);
      if (r is Map) insights = Map<String, dynamic>.from(r);
    } catch (_) {}
    try {
      final r = await api.get('/ai/injury-risk/$n', query: q);
      if (r is Map) risk = Map<String, dynamic>.from(r);
    } catch (_) {}
    try {
      // 30 days, not the server's default of 7: the check-in result needs
      // the last day that is not today, which can be further back.
      final r = await api.get(
        '/wellness/history/$n',
        query: {...q, 'days': '30'},
      );
      // The endpoint wraps its rows as {"history": [...]}. Reading it as a
      // bare list quietly returned nothing, so every athlete looked like
      // they had never checked in.
      final rows = r is Map ? r['history'] : r;
      if (rows is List) {
        history = rows.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {}

    return {'insights': insights, 'risk': risk, 'history': history};
  }

  Future<List<Map<String, dynamic>>> injuries(
    String academyId,
    String name,
  ) async {
    final res = await api.get(
      '/injuries/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    return res is List ? res.whereType<Map<String, dynamic>>().toList() : [];
  }

  /// This week's report. Before Saturday the backend returns a
  /// "week in progress" marker instead of a half-finished report — it will
  /// not spend tokens summarising a week that has not happened yet.
  Future<Map<String, dynamic>> weeklyReport(
    String academyId,
    String name,
  ) async {
    final res = await api.get(
      '/reports/weekly/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    return res is Map ? Map<String, dynamic>.from(res) : const {};
  }

  Future<Map<String, dynamic>> weeklySummary(
    String academyId,
    String name,
  ) async {
    final res = await api.get(
      '/ai/weekly-summary/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    return res is Map ? Map<String, dynamic>.from(res) : const {};
  }

  /// The parent-facing version: recovery and effort, never a risk verdict.
  Future<Map<String, dynamic>> parentView(String academyId, String name) async {
    final res = await api.get(
      '/ai/parent-recovery/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    return res is Map ? Map<String, dynamic>.from(res) : const {};
  }

  Future<void> addReportNote(String academyId, String reportId, String note) =>
      api.patch(
        '/reports/weekly/$reportId/note',
        {'note': note},
        query: {'academy_id': academyId},
      );
}
