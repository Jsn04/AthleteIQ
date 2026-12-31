import 'dart:convert';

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

/// What the server answers for straights and starts, beginners, one hour.
final skatingPlan = jsonDecode(r'''{
 "session_title": "Speed skating: Straights and starts",
 "coach_note": "Technique before speed. When the form goes, the set is over.",
 "intensity_level": "Medium",
 "warning": "Starts are heavy on young knees. Full rest between them, and fewer for children who are growing fast.",
 "level": "beginner",
 "blocks": [
  {
   "name": "Warm-up",
   "duration_min": 17,
   "objective": "Warm muscles and the right position before anything else",
   "drills": [
    {
     "name": "Easy skating and loosening up",
     "duration_min": 11,
     "setup": "Easy laps, then ankles, knees, hips and shoulders. Check helmets, guards, laces and the ground.",
     "coaching_cue": "You can still talk while you skate"
    },
    {
     "name": "Speed skating position",
     "duration_min": 6,
     "setup": "Skaters in two lines, arm’s length apart. You stand to the side, so you see knees and backs.",
     "coaching_cue": "Hips back and down. Chest over the knees. Eyes ahead",
     "sets": 4,
     "work": "20 seconds",
     "rest": "40 seconds",
     "look_for": [
      "From the side: Knee at about 90 degrees, knee over the toes, back almost flat.",
      "From the front: Knees and toes point the same way. Shoulders level.",
      "Feet: Weight on the whole foot. The heels stay down."
     ],
     "fix": [
      {
       "see": "Knees fall inwards",
       "do": "Ask for a little pressure on the outside of the feet. Put a ball between the knees if it does not help."
      },
      {
       "see": "Hips stay high, only the back bends",
       "do": "Stand beside them, hold a hand at hip height and ask them to sit down to it."
      },
      {
       "see": "Weight on the toes",
       "do": "Ask them to wiggle their toes. That is only possible with the weight further back."
      }
     ],
     "easier": "Sit on a box or bench and lift off by one centimetre.",
     "harder": "Close the eyes, or rock slowly from foot to foot while holding.",
     "safety": null,
     "lesson": "position"
    }
   ]
  },
  {
   "name": "Straights",
   "duration_min": 18,
   "objective": "Sit low, push to the side, and bring the foot back under your body.",
   "drills": [
    {
     "name": "One leg balance",
     "duration_min": 5,
     "setup": "Pairs. One works, one watches the ankle and counts out loud.",
     "coaching_cue": "Stand tall on the ankle. Sit, do not stand. Look at one point",
     "sets": 4,
     "work": "5 seconds each leg",
     "rest": "20 seconds",
     "look_for": [
      "Ankle: Upright. It does not fall inwards.",
      "Hips: Level, both hip bones at one height.",
      "Shoulders: Quiet. The arms are not used to save the balance."
     ],
     "fix": [
      {
       "see": "Ankle falls inwards",
       "do": "Check the laces first. Then ask them to press the little toe into the ground."
      },
      {
       "see": "They stand up to balance",
       "do": "Start lower and hold for a shorter time."
      },
      {
       "see": "Free hip drops",
       "do": "Ask them to lift that hip pocket up."
      }
     ],
     "easier": "Toe of the free foot stays on the ground, one hand on a rail.",
     "harder": "Lift the toe, then swing the arms while holding.",
     "safety": null,
     "lesson": "balance"
    },
    {
     "name": "Side taps",
     "duration_min": 5,
     "setup": "One line facing you, enough room to stretch both legs sideways.",
     "coaching_cue": "Out to the side. Long leg. Soft tap",
     "sets": 4,
     "work": "20 seconds",
     "rest": "30 seconds",
     "look_for": [
      "Standing leg: Stays bent. The knee does not straighten when the other leg goes out.",
      "Push leg: Goes straight out to the side, not backwards, until the knee is straight.",
      "Head: Stays in place."
     ],
     "fix": [
      {
       "see": "Leg goes backwards",
       "do": "Stand behind them. They must not touch you with the foot."
      },
      {
       "see": "Body leans to the other side",
       "do": "Ask for a smaller step and bring the nose back over the knee."
      },
      {
       "see": "Leg stops halfway",
       "do": "Put a marker where the foot should reach."
      }
     ],
     "easier": "Without arms, hands on the back.",
     "harder": "Add the arms and speed up, or add a rubber band around the ankles.",
     "safety": null,
     "lesson": "shuffle"
    },
    {
     "name": "Full front stride",
     "duration_min": 8,
     "setup": "Straight of 80 to 100 metres. Film one length from the front and one from the side.",
     "coaching_cue": "Low and long. Push, then glide. Land under you",
     "sets": 4,
     "work": "1 length, easy",
     "rest": "60 seconds",
     "look_for": [
      "From the front: Push goes to the side. The new skate lands under the body.",
      "From the side: Hips at one height, knee bent, back almost flat.",
      "Arms: Opposite arm to leg, hand comes to the mouth."
     ],
     "fix": [
      {
       "see": "Everything gets quick and short",
       "do": "Ask for half the number of strides over the same distance."
      },
      {
       "see": "Arms swing across the body",
       "do": "Hands on the back for two lengths, then one arm, then both."
      },
      {
       "see": "Hips come up when tired",
       "do": "End the set. Technique first."
      }
     ],
     "easier": "Hands on the back and only half the speed.",
     "harder": "Keep the form while the speed goes up a little every 20 metres.",
     "safety": null,
     "lesson": "stride"
    }
   ]
  },
  {
   "name": "Starts",
   "duration_min": 17,
   "objective": "Turn the toes out, stay low, and push yourself forwards from the first step.",
   "drills": [
    {
     "name": "Ready position",
     "duration_min": 4,
     "setup": "Skaters on a line, 1.5 metres apart. You are the starter: on your marks, ready, whistle.",
     "coaching_cue": "Toes out. Lean into it. Freeze",
     "sets": 4,
     "work": "hold 3 seconds",
     "rest": "20 seconds",
     "look_for": [
      "Feet: Front toe turned out a little, back toe turned out more.",
      "Weight: On the front foot, shoulders in front of the knee.",
      "Stillness: Nothing moves between ready and the whistle."
     ],
     "fix": [
      {
       "see": "Skates roll away",
       "do": "Turn the back foot out more."
      },
      {
       "see": "Weight on the back foot",
       "do": "They should be able to lift the back foot for a moment."
      },
      {
       "see": "They move early",
       "do": "Change the waiting time, so nobody can guess it."
      }
     ],
     "easier": "In shoes, or holding a partner’s hands.",
     "harder": "Close the eyes and hold for 5 seconds.",
     "safety": null,
     "lesson": "ready"
    },
    {
     "name": "Knee drives",
     "duration_min": 5,
     "setup": "A line facing you, near a rail for beginners.",
     "coaching_cue": "Knee up, stop. Tall. Other arm",
     "sets": 3,
     "work": "8 lifts each leg",
     "rest": "40 seconds",
     "look_for": [
      "Lifted knee: Comes up to hip height.",
      "Standing leg: Almost straight and steady, toe turned out.",
      "Body: Tall. No leaning back."
     ],
     "fix": [
      {
       "see": "They lean back to lift the knee",
       "do": "Lift it less high."
      },
      {
       "see": "The foot lands in front",
       "do": "Put it down right beside the other foot."
      },
      {
       "see": "They lose balance",
       "do": "Hold the rail and add the stop later."
      }
     ],
     "easier": "In shoes.",
     "harder": "Walk forwards with it.",
     "safety": null,
     "lesson": "kneedrive"
    },
    {
     "name": "First four steps",
     "duration_min": 8,
     "setup": "Start line and a marker at 5 metres. Two skaters at a time.",
     "coaching_cue": "Push, do not lift. Long back leg. Quick, quick, quick, quick",
     "sets": 4,
     "work": "1 start",
     "rest": "90 seconds",
     "look_for": [
      "First push: Off the front leg, which stretches fully.",
      "First step: Lands with the toe out, under the hips.",
      "Chest: Comes up slowly, not at the first step."
     ],
     "fix": [
      {
       "see": "They pop up",
       "do": "Hold a stick at head height one metre after the line."
      },
      {
       "see": "The first step is too long",
       "do": "Put a line 40 cm in front and land before it."
      },
      {
       "see": "A slow second step",
       "do": "Clap the rhythm of the four steps."
      }
     ],
     "easier": "Walk through the four steps slowly.",
     "harder": "Race a partner over 5 metres.",
     "safety": "Hard starts are heavy on young knees. No more than 6 to 8 in one session, and fewer while a child is growing fast.",
     "lesson": "first3"
    }
   ]
  },
  {
   "name": "Cool-down",
   "duration_min": 8,
   "objective": "Bring the pulse down and stretch",
   "drills": [
    {
     "name": "Slow laps and stretching",
     "duration_min": 8,
     "setup": "Slow laps, then thighs, hips, calves and lower back, 30 seconds each.",
     "coaching_cue": "Breathe out into the stretch"
    }
   ]
  }
 ],
 "modifications": [
  {
   "athlete_name": "Kabir",
   "flag": "MODIFIED",
   "modification": "One set less in every drill, and the easier version of it. No jumps and no hard starts."
  }
 ]
}''') as Map<String, Object?>;
