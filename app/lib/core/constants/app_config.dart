/// Where the backend lives, and the few numbers the whole app agrees on.
///
/// Override the host at build time:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
class AppConfig {
  AppConfig._();

  static const appName = 'AthleteIQ';

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://athleteiq-9r76.onrender.com',
  );

  /// The website, for the pages that stay there: pricing, payment, legal.
  static const siteUrl = 'https://athleteiqhq.com';

  /// Shown at the foot of the signed-out page. Kept in step with
  /// pubspec.yaml by hand; there is no build-time injection here yet.
  static const appVersion = '1.0.0';

  /// The backend sleeps on Render's free tier, so the first call of the day
  /// can take most of a minute to wake it.
  static const requestTimeout = Duration(seconds: 45);

  /// How many days of check-ins before a readiness score means anything.
  static const baselineDays = 14;
}
