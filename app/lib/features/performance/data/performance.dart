import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

// How an athlete's results have moved. The server works out the change; this
// only puts it into words, the same ones the website uses
// (frontend/src/components/performance/results.js).

const coachRating = 'Coach rating';

/// What each rating out of 5 means.
const ratingWords = [
  'Well below their best',
  'Below usual',
  'As usual',
  'Good',
  'Their best',
];

/// How a result can be measured.
const resultUnits = [
  ('sec', 'Time'),
  ('m', 'Metres'),
  ('cm', 'cm'),
  ('kg', 'kg'),
  ('reps', 'Reps'),
  ('points', 'Points'),
];

String _trim(num n, int places) =>
    n.toStringAsFixed(places).replaceFirst(RegExp(r'\.?0+$'), '');

String _number(num n, int places) =>
    n == n.roundToDouble() ? '${n.round()}' : _trim(n, places);

/// A result as a person would say it: 47.9 sec, 1:05.3, 40 kg, 4.7 out of 5.
String shownResult(num value, String unit) {
  if (unit == '/5') {
    return '${_number(double.parse(value.toStringAsFixed(1)), 1)} out of 5';
  }
  if (unit == 'sec' && value >= 60) {
    final minutes = value ~/ 60;
    final left = double.parse((value - minutes * 60).toStringAsFixed(2));
    return '$minutes:${left < 10 ? '0' : ''}${_number(left, 2)}';
  }
  return '${_number(value, 2)} $unit'.trim();
}

/// What was typed, as a number. Times can be 1:05.3. Null when it isn't one.
num? parsedResult(String text, String unit) {
  final t = text.trim().replaceFirst(',', '.');
  final clock = unit == 'sec'
      ? RegExp(r'^(\d{1,3}):([0-5]?\d(?:\.\d+)?)$').firstMatch(t)
      : null;
  final n = clock != null
      ? int.parse(clock[1]!) * 60 + double.parse(clock[2]!)
      : RegExp(r'^\d+(\.\d+)?$').hasMatch(t)
      ? num.parse(t)
      : 0;
  return n > 0 && n < 100000 ? n : null;
}

/// One thing that was measured, over time.
class Result {
  Result(Json r)
    : metric = '${r['metric'] ?? ''}',
      unit = '${r['unit'] ?? ''}',
      lowerIsBetter = r['lower_is_better'] == true,
      then = r['then'] as num? ?? 0,
      now = r['now'] as num? ?? 0,
      best = r['best'] as num? ?? 0,
      percent = r['percent'] as num? ?? 0,
      direction = '${r['direction'] ?? 'new'}',
      points = [
        for (final p in rowsOf(r['points']))
          if (p['value'] is num && DateTime.tryParse('${p['date']}') != null)
            (at: DateTime.parse('${p['date']}'), value: p['value'] as num),
      ];

  final String metric;
  final String unit;
  final bool lowerIsBetter;
  final num then;
  final num now;
  final num best;
  final num percent;

  /// better, worse, same or new.
  final String direction;
  final List<({DateTime at, num value})> points;

  bool get isRating => metric == coachRating;

  String get headline {
    final up = direction == 'better';
    return switch (direction) {
      'new' => 'First result',
      'same' => 'Holding steady',
      _ when unit == '/5' => up ? 'Training better' : 'Training below best',
      _ when unit == 'sec' =>
        '${_number(percent, 1)}% ${up ? 'faster' : 'slower'}',
      _ => '${_number(percent, 1)}% ${up ? 'better' : 'lower'}',
    };
  }

  String get change => direction == 'new'
      ? 'The next one shows the change.'
      : 'From ${shownResult(then, unit)} to ${shownResult(now, unit)}';
}

/// What one side of the picture says: results, the coach's notes or wellness.
typedef PicturePart = ({
  String key,
  String label,

  /// better, worse or same.
  String direction,

  /// green, yellow or red.
  String level,
  String text,

  /// Oldest first, and up is always better.
  List<double> points,
});

/// What the three sides say together.
class Picture {
  Picture(Json r)
    : level = '${r['level'] ?? ''}',
      title = '${r['title'] ?? ''}',
      text = '${r['text'] ?? ''}',
      parts = [
        for (final p in rowsOf(r['parts']))
          (
            key: '${p['key']}',
            label: '${p['label']}',
            direction: '${p['direction']}',
            level: '${p['level']}',
            text: '${p['text']}',
            points: [
              for (final n in p['points'] as List? ?? const [])
                if (n is num) n.toDouble(),
            ],
          ),
      ];

  final String level;
  final String title;
  final String text;
  final List<PicturePart> parts;
}

class Performance {
  Performance(Json r)
    : picture = r['picture'] is Json ? Picture(r['picture'] as Json) : null,
      results = [for (final x in rowsOf(r['results'])) Result(x)],
      weeks = [
        for (final w in rowsOf(r['weeks']))
          (w['sessions'] as num? ?? 0).toInt(),
      ];

  final Picture? picture;
  final List<Result> results;

  /// Sessions in each of the last weeks, oldest first.
  final List<int> weeks;

  bool get isEmpty =>
      picture == null && results.isEmpty && weeks.every((w) => w == 0);
}

/// One athlete's line on the team page.
class TeamLine {
  TeamLine(Json r)
    : id = r['id'],
      name = '${r['name'] ?? ''}',
      sport = '${r['sport'] ?? ''}',
      group = '${r['group'] ?? 'none'}',
      results = (r['results'] as num? ?? 0).toInt(),
      level = '${r['level'] ?? ''}',
      title = '${r['title'] ?? ''}',
      text = '${r['text'] ?? ''}',
      headline = '${r['headline'] ?? ''}';

  final Object? id;
  final String name;
  final String sport;

  /// improving, steady, slipping, or none before there are two results.
  final String group;
  final int results;
  final String level;
  final String title;
  final String text;
  final String headline;
}

typedef Measured = ({String metric, String unit});

class TeamPerformance {
  TeamPerformance(Json r)
    : team = [for (final t in rowsOf(r['team'])) TeamLine(t)],
      measured = [
        for (final m in rowsOf(r['measured']))
          (metric: '${m['metric']}', unit: '${m['unit']}'),
      ];

  TeamPerformance.of(this.team, this.measured);

  final List<TeamLine> team;

  /// What has been measured before, the most common first.
  final List<Measured> measured;
}

class PerformanceRepository {
  PerformanceRepository(this._api);

  final ApiClient _api;

  /// An athlete is not sent anything the coach wrote.
  Future<Performance> of(
    String academyId,
    String name, {
    required bool coach,
  }) async {
    final r = await _api.get(
      '/performance/${Uri.encodeComponent(name)}',
      query: {'academy_id': academyId, 'view': coach ? 'coach' : 'athlete'},
    );
    return Performance(r is Json ? r : const {});
  }

  Future<TeamPerformance> team(String academyId) async {
    final r = await _api.get('/performance', query: {'academy_id': academyId});
    return TeamPerformance(r is Json ? r : const {});
  }

  /// One thing measured for several athletes. All are saved, or none.
  Future<void> addSquad(
    String academyId, {
    required String metric,
    required String unit,
    required Map<String, num> results,
  }) => _api.post(
    '/performance/squad',
    {
      'metric': metric,
      'unit': unit,
      'results': [
        for (final MapEntry(:key, :value) in results.entries)
          {'athlete_name': key, 'value': value},
      ],
    },
    query: {'academy_id': academyId},
  );

  /// Returns the saved result's id, so that it can be taken back.
  Future<Object?> add(
    String academyId, {
    required String name,
    required String metric,
    required num value,
    required String unit,
  }) async {
    final r = await _api.post(
      '/performance',
      {'athlete_name': name, 'metric': metric, 'value': value, 'unit': unit},
      query: {'academy_id': academyId},
    );
    return r is Map ? r['id'] : null;
  }

  Future<void> remove(String academyId, Object id) =>
      _api.delete('/performance/$id', query: {'academy_id': academyId});
}
