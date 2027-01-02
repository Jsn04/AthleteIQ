import '../../../core/network/api_client.dart';
import 'session.dart';
import 'training_window.dart';

/// Every call that signs somebody in or out.
class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  /// The academy gate. Takes the academy's email or its name, as the website
  /// does, so a coach can sign in with whichever they remember.
  Future<Session> academyLogin(String emailOrName, String password) async {
    final body = await _api.post('/auth/academy-login', {
      'email': emailOrName.trim(),
      'password': password,
    });
    return _fromLogin(body as Map<String, dynamic>);
  }

  /// The new academy, and the password its coach signs in with at first.
  Future<({Session session, String coachPassword})> registerAcademy({
    required String name,
    required String email,
    required String password,
    required String academyType,
  }) async {
    final body = await _api.post('/auth/register-academy', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'academy_type': academyType,
    }) as Map<String, dynamic>;
    return (
      session: _fromLogin(body),
      coachPassword: (body['first_coach_password'] ?? '').toString(),
    );
  }

  /// Which coach a password belongs to: a sport, or blank for all of them.
  Future<({String sport, bool first, String pass})> coachLogin(
    String academyId,
    String password,
  ) async {
    final body = await _api.post('/auth/coach-login', {
      'academy_id': academyId,
      'password': password.trim(),
    }) as Map;
    return (
      sport: (body['coach_sport'] ?? '').toString(),
      first: body['first_password'] == true,
      pass: (body['pass'] ?? '').toString(),
    );
  }

  /// Sets the password of the head coach, or of the coach for one [sport].
  Future<void> changeCoachPassword(
    String academyId, {
    required String current,
    required String next,
    String sport = '',
  }) => _api.post('/auth/coach-password', {
    'academy_id': academyId,
    'coach_sport': sport,
    'current_password': current,
    'new_password': next,
  });

  /// Signing in as one athlete of an academy already on the phone. The
  /// roster never leaves the server: the backend matches the name and the
  /// password. A server from before [name] ignores it.
  Future<({String name, String sport, String pass})> athleteLogin({
    required String password,
    String? name,
    String? academyId,
    String? academyName,
  }) async {
    final body = await _api.post('/auth/athlete-login', {
      'password': password.trim(),
      'athlete_name': ?name,
      'academy_id': ?academyId,
      'academy_name': ?academyName,
    }) as Map<String, dynamic>;
    return (
      name: (body['athlete_name'] ?? body['name'] ?? '').toString(),
      sport: (body['sport'] ?? '').toString(),
      pass: (body['pass'] ?? '').toString(),
    );
  }

  /// A parent opening one child's page with the code the coach gave them.
  Future<({String name, String pass})> parentLogin(
    String academyId,
    String childsName,
    String code,
  ) async {
    final body = await _api.post('/auth/parent-login', {
      'academy_id': academyId,
      'athlete_name': childsName.trim(),
      'code': code.trim(),
    }) as Map;
    return (
      name: (body['athlete_name'] ?? '').toString(),
      pass: (body['pass'] ?? '').toString(),
    );
  }

  /// The code for one athlete's parents. Only a coach is given it.
  Future<String> parentCode(Object athleteId) async {
    final body = await _api.get('/auth/parent-code/$athleteId') as Map;
    return (body['code'] ?? '').toString();
  }

  Session _fromLogin(Map<String, dynamic> body) => Session(
    academyId: body['academy_id'].toString(),
    academyName: (body['academy_name'] ?? '').toString(),
    academyType: (body['academy_type'] ?? 'sport').toString(),
    plan: (body['plan'] ?? 'free').toString(),
    trialEndsAt: body['trial_ends_at']?.toString(),
    // Was `?.toString()`, which printed the map verbatim into settings.
    sessionTime: TrainingWindow.parse(body['session_time'])?.stored,
    coachName: (body['coach_name'] ?? '').toString(),
    academyPass: (body['pass'] ?? '').toString(),
  );

  /// Real academy and athlete counts for the sign-in screen, the same
  /// numbers the website's portal shows. Public, and the endpoint is
  /// written never to raise, so a failure here is not worth a message:
  /// the screen just leaves the block out.
  Future<({int academies, int athletes})?> platformCounts() async {
    try {
      final body = await _api.get('/auth/founding-status') as Map;
      final academies = (body['total_academies'] as num?)?.toInt() ?? 0;
      final athletes = (body['total_athletes'] as num?)?.toInt() ?? 0;
      if (academies <= 0) return null;
      return (academies: academies, athletes: athletes);
    } catch (_) {
      return null;
    }
  }

  /// Tell the backend what the coach is called. Returns the name as stored,
  /// which is trimmed and capped there rather than here.
  Future<String> setCoachName(String academyId, String name) async {
    final body = await _api.post('/auth/academy-profile', {
      'academy_id': academyId,
      'coach_name': name,
    });
    return ((body as Map)['coach_name'] ?? '').toString();
  }
}
