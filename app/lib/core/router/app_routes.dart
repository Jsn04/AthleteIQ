/// Every address in the app, in one place, so no screen builds a path by
/// hand and no typo survives a rename.
class AppRoutes {
  AppRoutes._();

  static const splash = '/splash';
  static const login = '/login';
  static const role = '/role';

  // The five tabs.
  static const home = '/home';
  static const people = '/people';
  static const log = '/log';
  static const plan = '/plan';
  static const inbox = '/inbox';

  // Pushed over the tabs.
  static const checkIn = '/check-in';
  static const meditation = '/meditation';
  static const vitals = '/vitals';
  static const academy = '/academy';
  static const upgrade = '/upgrade';
  static const parent = '/parent';
  static const broadcast = '/broadcast';

  /// The signed-in athlete's own profile.
  static const me = '/me';

  /// Every session a gym's trainers have logged. Gyms only.
  static const trainingLog = '/training-log';
  static const legal = '/legal';

  static String athlete(String name) => '/athlete/${Uri.encodeComponent(name)}';
  static String report(String name) => '/report/${Uri.encodeComponent(name)}';
  static String sport(String name) => '/sport/${Uri.encodeComponent(name)}';
  static String thread(String name) => '/inbox/${Uri.encodeComponent(name)}';
  static String legalPage(String page) => '/legal/$page';
}
