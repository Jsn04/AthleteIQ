import 'package:intl/intl.dart';

/// Dates and names, formatted the same way everywhere.
class Fmt {
  Fmt._();

  static final _day = DateFormat('d MMM');
  static final _dayYear = DateFormat('d MMM yyyy');
  static final _weekday = DateFormat('EEEE');
  static final _time = DateFormat('h:mm a');

  /// Server-written prose with the characters DM Sans cannot draw swapped
  /// for ones it can. The coach notes come back with U+2011 (a non-breaking
  /// hyphen), which has no glyph here and showed as "below_average".
  static String prose(Object? text) => (text ?? '')
      .toString()
      .replaceAll('\u2011', '-')
      .replaceAll('\u00a0', ' ')
      .trim();

  static String date(Object? value) {
    final d = _parse(value);
    return d == null ? '—' : _day.format(d);
  }

  static String fullDate(Object? value) {
    final d = _parse(value);
    return d == null ? '—' : _dayYear.format(d);
  }

  static String weekday(Object? value) {
    final d = _parse(value);
    return d == null ? '' : _weekday.format(d);
  }

  static String time(Object? value) {
    final d = _parse(value);
    return d == null ? '' : _time.format(d);
  }

  /// "Today", "Yesterday", "3 days ago", then a date.
  static String ago(Object? value) {
    final d = _parse(value);
    if (d == null) return '—';
    final days = DateTime.now()
        .difference(DateTime(d.year, d.month, d.day))
        .inDays;
    return switch (days) {
      <= 0 => 'Today',
      1 => 'Yesterday',
      < 7 => '$days days ago',
      _ => _day.format(d),
    };
  }

  /// First name only, which is how a coach reads a list of sixty.
  static String firstName(String full) {
    final parts = full.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? full : parts.first;
  }

  static String initials(String full) {
    final parts = full.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }

  static DateTime? _parse(Object? value) => switch (value) {
    DateTime d => d,
    String s => DateTime.tryParse(s)?.toLocal(),
    _ => null,
  };
}

/// The day the backend means by "today", in the academy's own time.
String todayIso() {
  final n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-'
      '${n.month.toString().padLeft(2, '0')}-'
      '${n.day.toString().padLeft(2, '0')}';
}

/// Swaps the model's and the sports-science vocabulary for words a coach
/// would use with a parent standing next to them.
///
/// Applied to text that comes back from the API, so it holds even when the
/// model reaches for jargon the prompt did not ask for.
String plainWords(String text) {
  const swaps = {
    'high deception risk': "effort and energy don't match",
    'deception risk': 'mismatch between effort and energy',
    'deception flag': 'mismatch between effort and energy',
    'under-loaded': 'on a light week',
    'underloaded': 'on a light week',
    'green risk': 'low risk',
    'amber risk': 'moderate risk',
    'red risk': 'high risk',
    'acwr': 'training load ratio',
  };
  var out = text;
  swaps.forEach((from, to) {
    out = out.replaceAllMapped(
      RegExp(RegExp.escape(from), caseSensitive: false),
      // Keep a sentence that began with the term starting with a capital.
      (m) => m.start == 0 || out[m.start - 1] == '.'
          ? to[0].toUpperCase() + to.substring(1)
          : to,
    );
  });
  return out;
}

/// Tidies a line that came out of the model before it is shown.
///
/// The model writes "a light 20.minute walk" often enough that coaches
/// notice, and it reaches for markdown the prompt never asked for. None of
/// this is worth a round trip to fix, and a redeploy would not help the
/// text already sitting in the twelve-hour cache.
///
/// Runs [plainWords] too, so one call covers both.
String cleanAiText(String text) {
  var out = text;

  // The model writes proper typographic punctuation: non-breaking
  // hyphens in "20\u2011minute" and "match\u2011intensity", curly quotes,
  // real ellipses. DM Sans as bundled has no glyph for several of them,
  // so they came out looking like a stray dot mid-word. Fold them to the
  // ASCII the font can draw rather than shipping a second font.
  const punctuation = {
    '\u2010': '-', // hyphen
    '\u2011': '-', // non-breaking hyphen
    '\u2012': '-', // figure dash
    '\u2015': '-', // horizontal bar
    '\u2018': "'", // curly quotes
    '\u2019': "'",
    '\u201A': "'",
    '\u201C': '"',
    '\u201D': '"',
    '\u2026': '...', // ellipsis
    '\u00A0': ' ', // non-breaking space
    '\u2009': ' ', // thin space
    '\u202F': ' ', // narrow no-break space
  };
  punctuation.forEach((from, to) => out = out.replaceAll(from, to));

  // Markdown the prompt never asked for.
  out = out.replaceAll(RegExp(r'\*\*|__|`'), '');
  out = out.replaceAll(RegExp(r'^\s*#{1,6}\s*', multiLine: true), '');
  out = out.replaceAll(RegExp(r'^\s*[-*•]\s+', multiLine: true), '');

  // Quotes wrapped round the whole line, which read as scare quotes.
  out = out.trim();
  while (out.length > 1 &&
      ((out.startsWith('"') && out.endsWith('"')) ||
          (out.startsWith("'") && out.endsWith("'")))) {
    out = out.substring(1, out.length - 1).trim();
  }

  // Runs of space, and a space left in front of its punctuation.
  out = out.replaceAll(RegExp(r'[ \t]{2,}'), ' ');
  out = out.replaceAll(RegExp(r'\s+([,.;:!?])'), r'$1');

  return plainWords(out.trim());
}

/// How long a drill runs, as the model wrote it.
///
/// It answers "DURATION:" with anything from "15" to "15-20 min". A bare
/// number on its own in the corner of a row is not a duration to anybody,
/// so give it a unit; leave the rest as written.
String drillDuration(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '';
  return RegExp(r'^\d+$').hasMatch(text) ? '$text min' : text;
}

/// "Today", "Yesterday", "3 days ago", then a date.
///
/// Compared by calendar day, not by elapsed hours: a session at 11pm and
/// one at 1am are a day apart to a trainer even though they are two hours
/// apart to the clock.
String relativeDay(DateTime? at) {
  if (at == null) return '';
  final now = DateTime.now();
  final days = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(at.year, at.month, at.day)).inDays;

  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';

  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final sameYear = at.year == now.year;
  return '${at.day} ${months[at.month - 1]}${sameYear ? '' : ' ${at.year}'}';
}
