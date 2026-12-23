import '../../../core/network/api_client.dart';
import '../../../core/utils/gate.dart';

/// What one athlete can see about themselves.
class AthleteRepository {
  AthleteRepository(this.api);

  final ApiClient api;

  static final _ai = Gate(6);

  Future<Map<String, dynamic>?> _map(String path, String academyId) async {
    final r = await api.get(path, query: {'academy_id': academyId});
    return r is Map ? Map<String, dynamic>.from(r) : null;
  }

  /// Thirty days, newest first. The endpoint wraps its rows.
  Future<List<Map<String, dynamic>>> history(
    String academyId,
    String name,
  ) async {
    final r = await api.get(
      '/wellness/history/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId, 'days': '30'},
    );
    final rows = r is Map ? r['history'] : r;
    return rows is List ? rows.whereType<Map<String, dynamic>>().toList() : [];
  }

  Future<Map<String, dynamic>?> insight(String academyId, String name) => _ai
      .run(() => _map('/ai/insights/${Uri.encodeComponent(name)}', academyId));

  Future<Map<String, dynamic>?> risk(String academyId, String name) => _ai.run(
    () => _map('/ai/injury-risk/${Uri.encodeComponent(name)}', academyId),
  );

  Future<bool> vitalsDone(String academyId, String name) async {
    final r = await _map(
      '/vitals/today/${Uri.encodeComponent(name)}',
      academyId,
    );
    return r?['submitted'] == true;
  }

  Future<Map<String, dynamic>?> record(String academyId, String name) async {
    final r = await api.get('/athletes', query: {'academy_id': academyId});
    if (r is! List) return null;
    final me = name.trim().toLowerCase();
    return r
        .whereType<Map<String, dynamic>>()
        .where((a) => '${a['name']}'.trim().toLowerCase() == me)
        .firstOrNull;
  }

  Future<void> saveRecord(
    String academyId,
    Object id,
    Map<String, dynamic> changes,
  ) => api.patch('/athletes/$id', changes, query: {'academy_id': academyId});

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

  /// The parent-facing version: recovery and effort, never a risk verdict.
  Future<Map<String, dynamic>> parentView(String academyId, String name) async {
    final res = await api.get(
      '/ai/parent-recovery/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId},
    );
    return res is Map ? Map<String, dynamic>.from(res) : const {};
  }

  Future<void> saveReportNote(Object reportId, String note) =>
      api.patch('/reports/weekly/$reportId/note', {'coach_note': note});

  /// Keeps a copy of the finished PDF, and returns its link when the server
  /// has somewhere to put it.
  Future<String?> uploadReport(
    String academyId,
    Object reportId,
    List<int> pdf,
  ) async {
    final r = await api.postBytes(
      '/reports/weekly/$reportId/pdf',
      pdf,
      type: 'application/pdf',
      query: {'academy_id': academyId},
    );
    return r is Map ? r['pdf_url'] as String? : null;
  }
}
