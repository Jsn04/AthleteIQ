/// The coach's password, as the website's login page checks it.
///
/// The website compares this in the browser, so parity here means a
/// comparison in the app. That is a role selector, not a credential: the
/// academy password is still what the server verifies, and nothing the
/// academy does not already own is behind this. It exists so a member
/// handed the phone cannot tap "I am the coach" and walk into the squad.
///
/// Because of that, the app never prints these words back at somebody who
/// got them wrong.
class CoachAccess {
  const CoachAccess._(this.sport);

  /// The one sport this coach looks after, or blank for all of them.
  final String sport;

  /// The same words the website accepts: one for the admin, and one per
  /// sport. Trimmed and case-folded, so a keyboard that capitalises the
  /// first letter does not lock the coach out.
  static CoachAccess? of(String entered) {
    final typed = entered.trim().toLowerCase();
    if (typed == 'admin123') return const CoachAccess._('');
    final sport = RegExp(r'^([a-z]+)coach123$').firstMatch(typed)?[1];
    if (sport == null) return null;
    return CoachAccess._(sport[0].toUpperCase() + sport.substring(1));
  }
}
