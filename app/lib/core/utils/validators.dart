/// Form checks, worded the way the message will be read.
class Validate {
  Validate._();

  static String? required(String? v, [String what = 'This']) =>
      (v == null || v.trim().isEmpty) ? '$what is required.' : null;

  static String? email(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Email is required.';
    final ok = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(s);
    return ok ? null : 'That does not look like an email address.';
  }

  /// Either an email or the academy's own name — the backend accepts both.
  static String? emailOrName(String? v) => (v == null || v.trim().isEmpty)
      ? 'Enter your email or academy name.'
      : null;

  static String? password(String? v, {int min = 6}) {
    final s = v ?? '';
    if (s.isEmpty) return 'Password is required.';
    if (s.length < min) return 'Use at least $min characters.';
    return null;
  }
}
