import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A stand-in for the server, with the answers in the shapes it sends.
class FakeApi {
  FakeApi({this.gym = false, this.blank = false, this.fail = false});

  final bool gym;

  /// An academy on its first day: nobody added, nothing logged.
  final bool blank;

  /// Every request comes back as a server error.
  final bool fail;

  /// The week is not over yet, so its report is not ready.
  bool midWeek = false;
  bool _soFar = false;

  /// What a coach signs in with, whose sport it is, and whether it's the first one.
  String coachPassword = 'old-test-pass';
  String coachSport = '';
  bool firstPassword = true;

  /// What the second athlete is called now, once they have changed it.
  String? renamed;

  final sent = <({String method, String path, Object? body})>[];

  static const names = [
    'Asha Rane',
    'Bilal Khan',
    'Chitra Venkataraghavan Iyer',
    'Dev Shah',
    'Esha Rao',
    'Farid Ali',
  ];
  static const _scores = [82, 64, 41, 77, 90, 58];

  http.Client get client => MockClient((r) async {
    final path = Uri.decodeComponent(r.url.path);
    sent.add((
      method: r.method,
      path: path,
      body: r.body.isEmpty ? null : jsonDecode(r.body),
    ));
    _soFar = r.url.queryParameters['so_far'] == 'true';
    if (r.method == 'PATCH' && path == '/athletes/2') {
      renamed = (sent.last.body! as Map)['name'] as String?;
    }
    if (fail) return http.Response('{"detail":"Server is resting."}', 500);
    if (path == '/auth/coach-login' &&
        (sent.last.body! as Map)['password'] != coachPassword) {
      return http.Response('{"detail":"That password isn\'t right."}', 401);
    }
    if (sent.last.body case {'current_password': final Object typed}
        when typed != 'old-test-pass') {
      return http.Response(
        '{"detail":"Your current password isn\'t right."}',
        403,
      );
    }
    if (sent.last.body case {'academy_password': final Object typed}
        when typed != 'academy-pass') {
      return http.Response(
        '{"detail":"That isn\'t the academy\'s password."}',
        403,
      );
    }
    return http.Response(
      jsonEncode(r.method == 'GET' ? _get(path) : _change(path)),
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  });

  /// Whether the coach asked for our own speed skating drills.
  bool get _skating => switch (sent.last.body) {
    {'coach_input': {'speed_skating': _}} => true,
    _ => false,
  };

  String _ago(int days) =>
      DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String();
  String _date(int days) => _ago(days).substring(0, 10);

  Map<String, Object?> _wellness(String name, int days) => {
    'id': '$name$days',
    'athlete_name': name,
    'energy': 5 + (days + name.length) % 5,
    'sleep': 6 + days % 4,
    'soreness': 2 + days % 5,
    'mood': 6 + (days * 3) % 4,
    'notes': days.isEven ? 'Felt good on the last set' : '',
    'created_at': _ago(days),
  };

  Map<String, Object?> _session(String name, int days) => {
    'id': 'g$name$days',
    'athlete_name': name,
    'logged_by': 'trainer',
    'workout_type': days.isEven ? 'Strength' : 'HIIT, Cardio',
    'session_duration': 60,
    'intensity': days.isEven ? 'Intense' : 'Moderate',
    'progression': 'Heavier',
    'goal_progress': 'On Track',
    'muscle_groups': ['Chest', 'Arms'],
    'notes': 'New best on bench press.',
    'created_at': _ago(days),
  };

  Object? _change(String path) => switch (path) {
    '/auth/academy-login' => {
      'academy_id': 'a1',
      'academy_name': 'Test Academy',
      'academy_type': gym ? 'gym' : 'sport',
      'plan': 'paid',
    },
    '/auth/athlete-login' => {
      'academy_id': 'a1',
      'academy_name': 'Test Academy',
      'academy_type': gym ? 'gym' : 'sport',
      'athlete_name': 'Bilal Khan',
      'sport': 'Skating',
    },
    '/auth/register-academy' => {
      'academy_id': 'a9',
      'academy_name': 'New Academy',
      'academy_type': 'sport',
      'plan': 'paid',
      'first_coach_password': coachPassword,
    },
    '/auth/coach-login' => {
      'coach_sport': coachSport,
      'first_password': firstPassword,
    },
    '/auth/athlete-reset' => {'password': 'kfu7-m3xq'},
    '/athletes/join' => {'id': 99, 'name': 'Meera Joshi', 'sport': 'Skating'},
    '/session-planner/generate' when _skating => {
      'status': 'success',
      'plan': skatingPlan,
    },
    '/session-planner/week' => {'status': 'success', 'week': skatingWeek},
    '/session-planner/swap' => {
      'status': 'success',
      'drill': {
        ...skatingWeek['days'][0]['sessions'][1]['blocks'][0]['drills'][1]
            as Map<String, dynamic>,
        'name': 'Swapped in',
      },
    },
    '/session-planner/generate' => {
      'status': 'ok',
      'plan': {
        'session_title': 'Speed and edge control',
        'intensity_level': 'Medium',
        'coach_note': 'Keep the group moving, short rests.',
        'warning': 'Two athletes are carrying fatigue.',
        'blocks': [
          {
            'name': 'Warm up',
            'duration_min': 15,
            'objective': 'Raise the heart rate',
            'drills': [
              {
                'name': 'Easy laps',
                'duration_min': 8,
                'setup': 'Six laps at a chatting pace.',
                'coaching_cue': 'Tall posture',
              },
            ],
          },
        ],
        'modifications': [
          {
            'athlete_name': names[2],
            'flag': 'REST',
            'modification': 'Light mobility only.',
          },
        ],
      },
    },
    _ => <String, Object?>{},
  };

  Object? _get(String path) {
    final last = path.split('/').last;
    final at = names.indexOf(last).clamp(0, names.length - 1);
    final score = _scores[at];
    final colour = score < 50
        ? 'red'
        : score < 68
        ? 'yellow'
        : 'green';

    if (path == '/wellness/session-time') {
      return {
        'session_time': {'start': '18:30', 'end': '20:00'},
      };
    }
    if (path == '/athletes') {
      if (blank) return [];
      return [
        for (final (i, n) in names.indexed)
          {
            'id': i + 1,
            'name': i == 1 ? renamed ?? n : n,
            'sport': gym
                ? (i.isEven ? 'Muscle Gain' : 'Weight Loss, Endurance')
                : (i < 4 ? 'Skating' : 'Cricket'),
            'age': 13 + i,
            'parent_name': 'Parent of $n',
            'parent_phone': '9876543210',
            if (i == 1)
              'medical_notes': 'Asthma. Keeps an inhaler in the kit bag.',
            if (i == 1) 'emergency_name': 'Sana Khan',
            if (i == 1) 'emergency_phone': '+91 91234 56780',
          },
      ];
    }
    if (path.endsWith('/photo')) return {'image': null};
    if (path == '/wellness/all' || path == '/wellness') {
      if (blank) return [];
      if (gym) return [for (final n in names.take(4)) _session(n, 0)];
      return [for (final n in names.take(4)) _wellness(n, 0)];
    }
    if (path.startsWith('/wellness/history')) {
      return {
        'history': [
          if (!blank)
            for (var d = 1; d < 10; d++) ...[
              if (gym && d.isOdd) _session(last, d),
              _wellness(last, d),
            ],
        ],
      };
    }
    if (path.startsWith('/wellness/training-log')) {
      return {
        'logs': [
          if (!blank)
            for (var d = 0; d < 4; d++)
              {
                'athlete_name': last,
                'intensity': 'Medium',
                'rpe': 6,
                'duration': 60,
                'coach_notes': 'Steady work',
                'created_at': _ago(d),
              },
        ],
      };
    }
    if (path == '/wellness/session-status') {
      return {'reminder_level': 'none', 'logged_today': true};
    }
    if (path.startsWith('/ai/insights')) {
      if (blank) return <String, Object?>{};
      return {
        'score': score,
        'risk': colour,
        'athlete_message': 'You slept 4/10 and your legs are sore at 7/10.',
        'athlete_advice': 'Do only light skating today and go to bed early.',
        'insight': 'Sleep was 4/10, which is lower than usual.',
        'coach_advice': 'Keep this session short and skip the sprints.',
        'baseline_days': 9,
        'baseline_active': true,
        'confidence': {'enough_data': true, 'score': 74, 'flags': <String>[]},
        'deviations': {
          'energy': {'value': 7, 'mean': 6.1, 'status': 'above'},
          'sleep': {'value': 6, 'mean': 7.2, 'status': 'low'},
          'soreness': {'value': 3, 'mean': 3.1, 'status': 'normal'},
          'mood': {'value': 4, 'mean': 6.8, 'status': 'below'},
        },
        'metrics': {
          'readiness': score,
          'readiness_trend': [
            for (var d = 6; d >= 0; d--)
              {'date': _date(d), 'score': (score + d * 2).clamp(0, 100)},
          ],
          'usual_wellness': {
            'sleep': 7.2,
            'energy': 6.1,
            'soreness': 3.1,
            'mood': 6.8,
          },
          'load_bands': {'low': 0.8, 'caution': 1.3, 'high': 1.5},
        },
      };
    }
    if (path.startsWith('/ai/injury-risk')) {
      if (blank) return <String, Object?>{};
      return {
        'injury_risk_score': 100 - score,
        'risk_level': 100 - score >= 70
            ? 'red'
            : 100 - score >= 40
            ? 'yellow'
            : 'green',
        'acwr': 1.18,
        'verdict': 'Load is steady.',
        'metrics': {
          'risk_tier': 'Moderate',
          'load_bands': {'low': 0.8, 'caution': 1.3, 'high': 1.5},
        },
        'signals': [
          'Training spike — ACWR 1.18 above normal',
          'Baseline alert: Sleep 1.8 std devs below personal normal',
        ],
        'ml_risk_score': 22,
      };
    }
    if (path.startsWith('/ai/parent-recovery')) {
      return {
        'risk_level': 'green',
        'coach_message': 'Rest well tonight.',
        'exercises': [
          for (final x in ['Hip stretch', 'Slow breathing'])
            {'name': x, 'duration': '5 min', 'how': 'Slowly.', 'why': 'Rest.'},
        ],
      };
    }
    if (path.startsWith('/injuries')) {
      return [
        if (!blank)
          {
            'id': 1,
            'athlete_name': last,
            'body_part': 'Knee',
            'injury_type': 'Sprain',
            'severity': 'moderate',
            'status': 'active',
            'date_occurred': _date(12),
            'notes': 'Fell on a corner',
          },
      ];
    }
    if (path.startsWith('/attendance')) {
      return [
        if (!blank && path != '/attendance/today')
          for (var d = 0; d < 9; d++)
            {'date': _date(d), 'status': d % 4 == 2 ? 'absent' : 'present'},
      ];
    }
    if (path.startsWith('/vitals')) return {'submitted': false};
    if (path == '/messages/threads') {
      return {
        'threads': [
          if (!blank)
            for (final (i, n) in names.take(4).indexed)
              {
                'athlete_name': n,
                'last_text': 'See you at 5, and bring the spare wheels',
                'last_sender': i.isEven ? 'athlete' : 'coach',
                'last_at': _ago(i),
                'unread_count': i.isEven ? 2 : 0,
              },
        ],
      };
    }
    if (path.startsWith('/messages/')) {
      return {
        'messages': [
          if (!blank) ...[
            {
              'id': 1,
              'sender': 'coach',
              'text': 'Nice work today. Easy session tomorrow.',
              'created_at': _ago(1),
            },
            {
              'id': 2,
              'sender': 'athlete',
              'text': 'Thanks coach!',
              'created_at': _ago(1),
            },
          ],
        ],
      };
    }
    if (path == '/performance') {
      Map<String, Object?> line(int i, String group, num percent) => {
        'id': i + 1,
        'name': names[i],
        'sport': i < 4 ? 'Skating' : 'Cricket',
        'group': blank ? 'none' : group,
        'percent': percent,
        'level': group == 'slipping' ? 'red' : 'green',
        'title': group == 'slipping' ? 'Slipping, and worn out' : 'Improving',
        'text': 'Results are getting better and their body is coping.',
        'headline':
            '500 m: $percent% ${group == 'slipping' ? 'slower' : 'faster'}.',
      };
      return {
        'team': [
          line(0, 'improving', 7),
          line(1, 'slipping', 4.9),
          line(2, 'steady', 0),
          line(3, 'none', 0),
          line(4, 'none', 0),
        ],
        'measured': [
          if (!blank) {'metric': '500 m', 'unit': 'sec', 'count': 3},
          if (!blank) {'metric': 'Squat', 'unit': 'kg', 'count': 1},
        ],
      };
    }
    if (path.startsWith('/performance')) {
      Map<String, Object?> result(
        String metric,
        String unit,
        String direction,
        List<num> then,
        List<num> values,
      ) => {
        'metric': metric,
        'unit': unit,
        'lower_is_better': unit == 'sec',
        'then': then[0],
        'now': then[1],
        'percent': then[2],
        'best': then[1],
        'direction': direction,
        'points': [
          for (final (i, v) in values.indexed)
            {'id': 'p$i', 'date': _date((values.length - i) * 7), 'value': v},
        ],
      };
      return {
        'picture': blank
            ? null
            : {
                'level': 'red',
                'title': 'Slipping, and worn out',
                'text': 'Results are dropping while they are run down: their check-ins and the coach\'s notes both show it. Rest comes first. Speed comes back once they recover.',
                'parts': [
                  {
                    'key': 'timing',
                    'label': 'Results',
                    'direction': 'worse',
                    'level': 'red',
                    'text': '500 m: 4.9% slower, and 200 m and 1000 m too.',
                    'points': [-49.4, -49.6, -50.4, -51.8, -52.7],
                  },
                  {
                    'key': 'notes',
                    'label': "Coach's notes",
                    'direction': 'same',
                    'level': 'red',
                    'text': '5 of the last 5 notes are worrying.',
                    'points': [-.3, -.7, -.3, -1, -1],
                  },
                  {
                    'key': 'wellness',
                    'label': 'Wellness',
                    'direction': 'same',
                    'level': 'red',
                    'text': 'They feel worn out (29 out of 100).',
                    'points': [40, 36, 30, 33, 29],
                  },
                ],
              },
        'results': [
          if (!blank) ...[
            result('Coach rating', '/5', 'better', [3, 4.7, 56], [3, 3, 4, 5]),
            result(
              '500 m',
              'sec',
              'better',
              [52.1, 48.5, 6.9],
              [52.8, 52.1, 51.4, 49.9, 49.1, 48.4, 47.9],
            ),
            result('Squat', 'kg', 'worse', [45, 40, 11.1], [45, 42.5, 40]),
          ],
        ],
        'weeks': [
          for (final n in blank ? [0, 0] : [2, 3, 0, 4, 3, 4, 4, 3])
            {'week': _date(7), 'sessions': n, 'minutes': n * 60},
        ],
      };
    }
    if (path.startsWith('/reports/weekly') && midWeek && !_soFar) {
      return {
        'week_in_progress': true,
        'week_start': _date(3),
        'week_end': _date(-3),
        'days_remaining': 3,
        'checkins_so_far': 4,
        'sessions_so_far': 3,
      };
    }
    if (path.startsWith('/reports/weekly')) {
      return {
        'week_in_progress': false,
        'performance': '500 m: 7% faster, and 200 m too.',
        if (midWeek) 'so_far': {'day': 4, 'of': 7},
        'report_id': midWeek ? null : 7,
        'week_start': _date(9),
        'week_end': _date(3),
        'generated_at': _ago(2),
        'verdict': 'A steady week with one dip',
        'avg_readiness': 7.2,
        'delta': .4,
        'acwr': 1.18,
        'acute_load': 1240,
        'chronic_load': 1050,
        'sessions_present': 4,
        'sessions_total': 5,
        'attendance_pct': 80,
        'readiness_scores': [
          for (final (i, s) in [7, 7.4, 4.8, 6.2, 7.9].indexed)
            {'date': _date(9 - i), 'score': s},
        ],
        'attendance_by_day': {
          for (var i = 0; i < 5; i++)
            _date(9 - i): i == 2 ? 'absent' : 'present',
        },
        'flags': [
          {'date': _date(7), 'from': 7.4, 'to': 4.8, 'drop': 2.6},
        ],
        'flag_descriptions': ['A short night before a hard session.'],
        'injuries': [
          {
            'body_part': 'Knee',
            'injury_type': 'Sprain',
            'severity': 'mild',
            'status': 'recovering',
            'date_occurred': _date(8),
          },
        ],
        'next_steps': [
          {
            'title': 'Keep Tuesday light',
            'description': 'One easy session after the weekend.',
            'tag': 'coach',
          },
        ],
        'trend_summary': 'Energy fell midweek and came back.',
        'coach_note': '',
      };
    }
    if (path == '/auth/founding-status') {
      return {'total_academies': 6, 'total_athletes': 120};
    }
    return <String, Object?>{};
  }
}

/// Made by the server's own planner, so the shapes are the real ones.
Object? _made(String name) =>
    jsonDecode(File('test/support/$name.json').readAsStringSync());

/// Straights and starts, beginners, one hour.
final skatingPlan = _made('skating_plan')! as Map<String, dynamic>;

/// Skating on Monday, Wednesday and Friday, off skates on Monday and
/// Thursday, a race on Sunday.
final skatingWeek = _made('skating_week')! as Map<String, dynamic>;
