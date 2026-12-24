/// Every address in the app, in one place, so no screen builds a path by
/// hand and no typo survives a rename.
class AppRoutes {
  AppRoutes._();

  static const splash = '/splash';

  /// The academy's own sign-in, and then who is holding the phone.
  static const landing = '/welcome';
  static const role = '/role';

  /// A new athlete making their own profile, and changing it later.
  static const join = '/join';
  static const editProfile = '/edit-profile';

  /// The first page for whoever is signed in: coach, athlete or parent.
  static const home = '/home';

  static const checkIn = '/check-in';
  static const meditation = '/meditation';
  static const vitals = '/vitals';
  static const athletes = '/athletes';
  static const performance = '/performance';
  static const planner = '/session-planner';
  static const messages = '/messages';
  static const trainingLog = '/training-log';
  static const academy = '/academy-profile';

  static String athlete(String name) => '/athlete/${Uri.encodeComponent(name)}';
  static String thread(String name) => '/messages/${Uri.encodeComponent(name)}';
  static String sport(String name) => '/sport/${Uri.encodeComponent(name)}';
}
