import 'package:material_ui/material_ui.dart';

/// When the academy usually trains.
///
/// The backend holds this as `{"start": "17:00", "end": "19:00"}`. The app
/// used to keep whatever came back as a string, so a coach opening
/// settings saw the literal text `{end: 19:00, start: 17:00}`.
class TrainingWindow {
  const TrainingWindow(this.start, this.end);

  final TimeOfDay start;
  final TimeOfDay end;

  /// Reads every shape this value has had: the map the backend sends, the
  /// canonical "17:00-19:00" this class writes, a bare "18:00" from the
  /// single-time era, and the `{end: 19:00, start: 17:00}` text that a
  /// phone may already have saved from the bug this replaces.
  static TrainingWindow? parse(Object? raw) {
    if (raw == null) return null;

    if (raw is Map) {
      final s = _time(raw['start']?.toString());
      final e = _time(raw['end']?.toString());
      if (s == null) return null;
      return TrainingWindow(s, e ?? _plusTwo(s));
    }

    final text = raw.toString().trim();
    if (text.isEmpty) return null;

    // The map printed by toString, already sitting in SharedPreferences.
    if (text.startsWith('{') && text.contains(':')) {
      final found = <String, String>{};
      for (final part in text.replaceAll(RegExp(r'^\{|\}$'), '').split(',')) {
        final at = part.indexOf(':');
        if (at < 0) continue;
        found[part.substring(0, at).trim()] = part.substring(at + 1).trim();
      }
      final s = _time(found['start']);
      final e = _time(found['end']);
      if (s == null) return null;
      return TrainingWindow(s, e ?? _plusTwo(s));
    }

    final halves = text.split('-');
    final s = _time(halves.first);
    if (s == null) return null;
    final e = halves.length > 1 ? _time(halves[1]) : null;
    return TrainingWindow(s, e ?? _plusTwo(s));
  }

  static TimeOfDay? _time(String? v) {
    if (v == null) return null;
    final m = RegExp(r'(\d{1,2})\s*:\s*(\d{2})').firstMatch(v);
    if (m == null) return null;
    final h = int.parse(m[1]!), min = int.parse(m[2]!);
    if (h > 23 || min > 59) return null;
    return TimeOfDay(hour: h, minute: min);
  }

  /// A sensible end when only a start is known, rather than refusing the
  /// value and leaving the coach with "Not set".
  static TimeOfDay _plusTwo(TimeOfDay t) =>
      TimeOfDay(hour: (t.hour + 2) % 24, minute: t.minute);

  static String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';

  /// What gets kept on the phone. One string, so the stored shape stays
  /// simple, and unambiguous, so parse can always read it back.
  String get stored => '${_hhmm(start)}-${_hhmm(end)}';

  /// What the POST body needs. The endpoint reads `start` and `end` at the
  /// top level; the app used to send `{"session_time": "18:00"}`, which
  /// matched nothing, so every save quietly wrote the server's defaults.
  Map<String, String> get body => {'start': _hhmm(start), 'end': _hhmm(end)};

  /// "5:00 – 7:00 pm", in the phone's own 12- or 24-hour setting.
  String label(BuildContext context) {
    final l = MaterialLocalizations.of(context);
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    return '${l.formatTimeOfDay(start, alwaysUse24HourFormat: use24)} – '
        '${l.formatTimeOfDay(end, alwaysUse24HourFormat: use24)}';
  }
}
