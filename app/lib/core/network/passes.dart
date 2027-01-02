/// Who this phone is signed in as, for the server. It wants a pass with every
/// request (backend/access.py) and answers nothing without one. The session
/// keeps these; the client only reads them.
class Passes {
  Passes._();

  /// The academy's own, for before anybody has said who they are.
  static String academy = '';

  /// The coach's, athlete's or parent's.
  static String person = '';

  /// The server no longer takes the pass: that person, or the academy, has to
  /// sign in again.
  static void Function()? expired;

  /// A new pass came with a changed password or name.
  static void Function(String pass)? renewed;

  /// The server's words when a pass is missing or no longer good.
  static const signInAgain = 'Please sign in again.';

  static final _door = RegExp(
    r'^/(auth/(coach|athlete|parent)-login|athletes/join)$',
  );
  static final _renews = RegExp(
    r'^/(auth/(coach|athlete)-password|athletes/[^/]+)$',
  );

  static String forPath(String path) =>
      _door.hasMatch(path) || person.isEmpty ? academy : person;

  static bool renews(String method, String path) =>
      method != 'GET' && person.isNotEmpty && _renews.hasMatch(path);
}
