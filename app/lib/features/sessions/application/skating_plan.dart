import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/utils/json.dart';

List<Json> jsonList(Object? v) => v is List ? v.whereType<Json>().toList() : [];

int _int(Object? v) => (v is num ? v : num.tryParse('$v') ?? 0).round();

/// A speed skating drill's page on the website: 3D, and notes for the coach.
/// Without a [drill], all of them.
Uri lessonUri([String? drill]) => Uri.parse(
  '${AppConfig.siteUrl}/speed-skating/index.html${drill == null ? '' : '#$drill'}',
);

/// Light, for the PDFs.
String drillPicture(Object key) => 'assets/drills/$key.jpg';

/// Dark like the 3D, for the screen.
String screenPicture(Object key) => 'assets/shots/$key.jpg';

/// "4 x 20 seconds, rest 30 seconds", or just "8 minutes" for one long skate.
String dose(Json d) => _int(d['sets']) == 1 && d['rest'] == 'no rest'
    ? '${d['work']}'
    : '${d['sets']} x ${d['work']}, ${d['rest'] == 'no rest' ? 'no rest' : 'rest ${d['rest']}'}';

/// What a drill, a set of sprints or a game is known by. Null for free laps.
String? planKey(Json d) => (d['lesson'] ?? d['training']) as String?;

/// The drill whose picture goes with it.
String? planShows(Json d) => (d['lesson'] ?? d['show']) as String?;

bool isGame(Json d) => d['part'] == 'game';

/// What a coach can add to the drills.
const skatingExtras = {
  'sprint': 'Sprints',
  'pace': 'Leading and pacing',
  'game': 'Games',
};

String levelName(Object? level) =>
    '$level'.isEmpty ? '' : '$level'[0].toUpperCase() + '$level'.substring(1);

int planMinutes(Json plan) =>
    jsonList(plan['blocks']).fold(0, (a, b) => a + _int(b['duration_min']));

/// Every drill in order, with the block it belongs to.
List<({Json drill, String block})> planDrills(Json plan) => [
  for (final b in jsonList(plan['blocks']))
    for (final d in jsonList(b['drills'])) (drill: d, block: '${b['name']}'),
];

List<String> planLessons(Json plan) => [
  for (final d in planDrills(plan))
    if (planKey(d.drill) case final String key) key,
];

Set<String> planPictures(Json plan) => {
  for (final d in planDrills(plan))
    if (planShows(d.drill) case final String key) key,
};

/// The same plan with one drill changed.
Json withDrill(Json plan, int block, int index, Json drill) => {
  ...plan,
  'blocks': [
    for (final (bi, b) in jsonList(plan['blocks']).indexed)
      bi != block
          ? b
          : {
              ...b,
              'drills': [
                for (final (i, d) in jsonList(b['drills']).indexed)
                  i == index ? drill : d,
              ],
            },
  ],
};

/// The same week with one session changed.
Json withSession(Json week, int day, int index, Json plan) => {
  ...week,
  'days': [
    for (final (di, d) in jsonList(week['days']).indexed)
      di != day
          ? d
          : {
              ...d,
              'sessions': [
                for (final (i, s) in jsonList(d['sessions']).indexed)
                  i == index ? plan : s,
              ],
            },
  ],
};

/// Where the coach is in a drill, and what comes next. Null when it is done.
typedef DrillStep = ({int set, bool rest});

DrillStep? nextStep(DrillStep now, Json drill) {
  final sets = _int(drill['sets']);
  if (now.rest) return (set: now.set + 1, rest: false);
  if (now.set >= sets) return null;
  return _int(drill['rest_sec']) == 0
      ? (set: now.set + 1, rest: false)
      : (set: now.set, rest: true);
}

/// How long this step takes. Null when it is counted in reps, not seconds.
int? stepSeconds(DrillStep now, Json drill) => drill['sets'] == null
    ? _int(drill['duration_min']) * 60
    : (drill[now.rest ? 'rest_sec' : 'work_sec'] as num?)?.round();

String clockText(int s) => '${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}';

String skatingMessage(Json plan) {
  final m = StringBuffer(
    '*${plan['session_title']}*\n${levelName(plan['level'])}, ${planMinutes(plan)} min\n\n',
  );
  for (final b in jsonList(plan['blocks'])) {
    m.write('*${b['name']}, ${b['duration_min']} min*\n');
    for (final d in jsonList(b['drills'])) {
      m.write('• ${d['name']} (${d['duration_min']} min)\n');
      if (d['sets'] != null) m.write('   ${dose(d)}\n');
      if (d['lesson'] case final String key) m.write('   ${lessonUri(key)}\n');
      if (isGame(d)) m.write('   ${d['setup']}\n');
    }
    m.write('\n');
  }
  return '$m';
}

String weekMessage(Json week) {
  final m = StringBuffer(
    '*Week plan, ${levelName(week['level']).toLowerCase()}*\n\n',
  );
  for (final d in jsonList(week['days'])) {
    final sessions = jsonList(d['sessions']);
    m.write('*${d['day']}*${d['race'] == true ? ' (race)' : ''}: ');
    m.write(
      sessions.isEmpty
          ? 'rest\n'
          : '${sessions.map((s) => '${s['session_title']} (${planMinutes(s)} min)').join(' + ')}\n',
    );
  }
  m.write('\nAll drills in 3D: ${lessonUri()}');
  return '$m';
}

/// The week stays on this phone until the coach makes a new one.
abstract final class SavedWeek {
  static String _key(String academyId) => 'skating_week_$academyId';

  static Future<Json?> read(String academyId) async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = jsonDecode(p.getString(_key(academyId)) ?? 'null');
      return v is Json && v['days'] is List ? v : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String academyId, Json? week) async {
    final p = await SharedPreferences.getInstance();
    week == null
        ? await p.remove(_key(academyId))
        : await p.setString(_key(academyId), jsonEncode(week));
  }
}
