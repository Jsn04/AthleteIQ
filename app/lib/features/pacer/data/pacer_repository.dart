import '../../../core/network/api_client.dart';
import '../../auth/data/session.dart';

/// What came back: an answer, or the reason there is not one.
typedef PacerReply = ({String answer, String? reason});

/// Pacer's one endpoint, shared with the website.
class PacerRepository {
  PacerRepository(this._api);

  final ApiClient _api;

  Future<PacerReply> ask(
    Session me,
    String question, {
    String about = '',
    List<Map<String, String>> history = const [],
  }) async {
    try {
      final res = await _api.post(
        '/assistant/ask',
        {
          'question': question,
          'history': history,
          'about': about,
          'role': me.role,
          'athlete_name': me.isCoach ? '' : me.athleteName,
          'coach_sport': me.coachSport,
          'gym': me.isGym,
        },
        query: {'academy_id': me.academyId},
      );
      final body = res is Map ? res : const {};
      final answer = (body['answer'] ?? '').toString().trim();
      if (body['handoff'] == true || answer.isEmpty) {
        return (answer: '', reason: (body['reason'] ?? 'unsure').toString());
      }
      return (answer: answer, reason: null);
    } on ApiException catch (e) {
      return (
        answer: '',
        reason: e.isRateLimited
            ? 'busy'
            : e.statusCode == null
            ? 'offline'
            : 'error',
      );
    }
  }
}
