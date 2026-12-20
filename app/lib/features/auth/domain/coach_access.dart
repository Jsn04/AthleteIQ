/// The coach/admin password, as the website's login page checks it.
///
/// The website compares this in the browser, so parity here means a
/// comparison in the app. That is a role selector, not a credential: the
/// academy password is still what the server verifies, and nothing the
/// academy does not already own is behind this. It exists so a member
/// handed the phone cannot tap "I am the coach" and walk into the squad.
abstract final class CoachAccess {
  /// Same string the website accepts for the admin role.
  static const _admin = 'admin123';

  /// True when [entered] unlocks the coach side. Trimmed and case-folded
  /// exactly as the website does, so a keyboard that capitalises the first
  /// letter does not lock the coach out.
  static bool allows(String entered) => entered.trim().toLowerCase() == _admin;
}
