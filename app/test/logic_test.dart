import 'package:athleteiq/features/athlete/presentation/widgets/athlete_cards.dart'
    show daysWith;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athleteiq/core/network/api_client.dart';
import 'package:athleteiq/core/router/app_router.dart';
import 'package:athleteiq/core/router/app_routes.dart';
import 'package:athleteiq/features/auth/data/session.dart';
import 'package:athleteiq/features/checkin/data/checkin_repository.dart';
import 'package:athleteiq/features/checkin/data/offline_queue.dart';
import 'package:athleteiq/features/messages/data/messages_repository.dart';
import 'package:athleteiq/features/messages/presentation/messages_screen.dart';
import 'package:athleteiq/features/profile/data/athlete_profile.dart';
import 'package:athleteiq/core/utils/json.dart';
import 'package:athleteiq/features/sessions/application/skating_plan.dart';
import 'package:athleteiq/features/sessions/presentation/plan_output.dart';
import 'package:athleteiq/features/sessions/presentation/skating_pdf.dart';
import 'package:athleteiq/features/sessions/presentation/session_planner_screen.dart';
import 'package:athleteiq/features/squad/application/squad_providers.dart';
import 'package:athleteiq/features/vitals/domain/pulse.dart';

import 'support/fake_api.dart';

Session _as(String role) =>
    Session(academyId: 'a1', academyName: 'Test', role: role);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('who may open what', () {
    String? go(Session? me, String at) =>
        redirectFor(booted: true, session: me, at: at);

    test('nobody signed in sees only the welcome page', () {
      expect(go(null, AppRoutes.home), AppRoutes.landing);
      expect(go(null, AppRoutes.landing), isNull);
    });

    test('a new athlete can reach the profile form before picking a role', () {
      expect(go(_as('none'), AppRoutes.join), isNull);
      expect(go(_as('none'), AppRoutes.home), AppRoutes.role);
    });

    test('athletes and parents are kept out of staff pages', () {
      for (final role in ['athlete', 'parent']) {
        for (final at in [
          AppRoutes.athletes,
          AppRoutes.messages,
          AppRoutes.athlete('Asha Rane'),
          AppRoutes.sport('Skating'),
        ]) {
          expect(go(_as(role), at), AppRoutes.home, reason: '$role $at');
        }
      }
      expect(go(_as('coach'), AppRoutes.athlete('Asha Rane')), isNull);
    });

    test('only an athlete edits a profile', () {
      expect(go(_as('athlete'), AppRoutes.editProfile), isNull);
      expect(go(_as('parent'), AppRoutes.editProfile), AppRoutes.home);
    });

    test('nothing opens before the stored session is read', () {
      expect(
        redirectFor(booted: false, session: null, at: AppRoutes.home),
        AppRoutes.splash,
      );
    });
  });

  group('inbox', () {
    Thread t(String name, String at) => Thread(
      athleteName: name,
      lastText: 'Hi',
      lastSender: 'athlete',
      lastAt: at,
      unreadCount: 1,
    );

    test('latest first, then the silent ones by name', () {
      final rows = inbox(
        ['Zara', 'Asha', 'Dev', 'Bilal'],
        [t('Dev', '2026-12-20T08:00:00Z'), t('Zara', '2026-12-22T08:00:00Z')],
      );
      expect(rows.map((r) => r.athleteName), ['Zara', 'Dev', 'Asha', 'Bilal']);
    });
  });

  test('two check-ins in a day are one active day', () {
    expect(
      daysWith([
        {'created_at': '2026-12-23T06:00:00'},
        {'created_at': '2026-12-23T09:00:00'},
        {'created_at': '2026-12-22T06:00:00'},
        {'created_at': null},
      ]),
      2,
    );
  });

  group('squad readiness', () {
    test('averages who is known and counts who should ease off', () {
      final s = SquadReadiness(5, [
        {'score': 90, 'risk': 'green'},
        {'score': 59, 'risk': 'yellow'},
        {'score': 80, 'risk': 'red'},
        {'score': 70, 'risk': 'green'},
        null,
        // Nothing recent to go on.
        {'score': null, 'risk': 'unknown'},
      ]);
      expect((s.known, s.average), (4, 75));
      expect((s.rest, s.modified, s.push), (1, 1, 1));
    });

    test('is zero, and does not divide by it, with no answers', () {
      expect(SquadReadiness(3, [null, null, null]).average, 0);
    });

    test('the worse of two verdicts wins', () {
      expect(worstRisk({'score': 80}, {'risk_level': 'HIGH'}), 'red');
      // A colour the assistant wrote does not count, only the score.
      expect(
        worstRisk({'score': 80, 'risk': 'red'}, {'risk_level': 'green'}),
        'green',
      );
      expect(worstRisk(null, null), 'unknown');
    });
  });

  test('a plan reads well as a message, with parts missing', () {
    final m = planMessage({
      'session_title': 'Speed',
      'intensity_level': 'Medium',
      'blocks': [
        {
          'name': 'Warm up',
          'duration_min': 10,
          'drills': [
            {'name': 'Laps', 'duration_min': 10},
          ],
        },
      ],
    });
    expect(m, contains('*Speed*'));
    expect(m, contains('• Laps (10 min)'));
    expect(m, isNot(contains('null')));
    expect(m, isNot(contains('Individual')));
  });

  group('skating plans', () {
    test('are shared with the sets, the lesson and the days', () {
      final m = skatingMessage(skatingPlan);
      expect(m, contains(RegExp(r'\d+ x .+, rest ')));
      expect(m, contains('/speed-skating/index.html#dloop'));
      expect(m, contains('Half a lap'.toLowerCase()));
      expect(m, isNot(contains('null')));
      final w = weekMessage(skatingWeek);
      expect(w, contains('*Tuesday*: rest'));
      expect(w, contains('*Sunday* (race)'));
      expect(w, contains(' + '));
      expect(w, isNot(contains('null')));
    });

    test('run work, rest, work, and then the next drill', () {
      final d = {
        'sets': 2,
        'work': '20 seconds',
        'rest': '30 seconds',
        'work_sec': 20,
        'rest_sec': 30,
      };
      const start = (set: 1, rest: false);
      final rest = nextStep(start, d)!;
      expect(rest, (set: 1, rest: true));
      expect(stepSeconds(rest, d), 30);
      final again = nextStep(rest, d)!;
      expect(again, (set: 2, rest: false));
      expect(nextStep(again, d), isNull);
      // No rest goes straight on, and reps have no clock.
      final reps = {'sets': 2, 'work': '8 squats', 'rest_sec': 0};
      expect(nextStep(start, reps), (set: 2, rest: false));
      expect(stepSeconds(start, reps), isNull);
      expect(stepSeconds(start, {'duration_min': 5}), 300);
      expect(clockText(65), '1:05');
    });

    test('know a sprint, a long skate and a game by their own names', () {
      final byPart = {
        for (final d in planDrills(skatingPlan)) d.drill['part']: d.drill,
      };
      for (final part in skatingExtras.keys) {
        expect(planKey(byPart[part]!), isNotNull, reason: part);
        expect(planShows(byPart[part]!), isNotNull, reason: part);
      }
      expect(isGame(byPart['game']!), isTrue);
      expect(planKey(planDrills(skatingPlan).first.drill), isNull);
      expect(
        dose({'sets': 1, 'work': '8 minutes', 'rest': 'no rest'}),
        '8 minutes',
      );
    });

    test('change one drill only', () {
      final p = withDrill(skatingPlan, 1, 0, {'name': 'New'});
      expect(
        planDrills(p).where((d) => d.drill['name'] == 'New'),
        hasLength(1),
      );
      expect(planDrills(p), hasLength(planDrills(skatingPlan).length));
      expect(jsonEncode(skatingPlan), isNot(contains('"New"')));
    });

    test('have a picture in the app for every drill', () {
      final keys = {
        for (final d in skatingWeek['days'] as List)
          for (final s in d['sessions'] as List) ...planPictures(s as Json),
        ...planPictures(skatingPlan),
      };
      expect(keys.length, greaterThan(12));
      for (final k in keys) {
        expect(File(drillPicture(k)).existsSync(), isTrue, reason: k);
        expect(File(screenPicture(k)).existsSync(), isTrue, reason: k);
      }
    });

    test('print as a PDF, a week with every day', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final one = await sessionPdf(skatingPlan, academy: 'Team');
      final all = await weekPdf(skatingWeek);
      expect(ascii.decode(one.sublist(0, 5)), '%PDF-');
      expect(all.length, greaterThan(one.length));
      final folder = Platform.environment['SHOTS'];
      if (folder != null) {
        File('$folder/app_session.pdf').writeAsBytesSync(one);
        File('$folder/app_week.pdf').writeAsBytesSync(all);
      }
    });
  });

  group('pulse', () {
    List<double> wave(double bpm, {double noise = 0}) {
      final r = math.Random(1);
      return [
        for (var i = 0; i < 450; i++)
          140 +
              4 * math.sin(2 * math.pi * bpm / 60 * i / 30) +
              noise * (r.nextDouble() - .5),
      ];
    }

    for (final bpm in [62.0, 88.0, 120.0]) {
      test('finds $bpm beats a minute', () {
        final r = readPulse(wave(bpm, noise: 1), 30)!;
        expect(r.heartRate, closeTo(bpm, 4));
        expect(r.accuracy, inInclusiveRange(30, 99));
      });
    }

    test('a still picture has no pulse', () {
      expect(readPulse(List.filled(450, 140), 30), isNull);
    });
  });

  group('offline check-ins', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dev.fluttercommunity.plus/connectivity'),
            (call) async => ['wifi'],
          );
    });

    CheckinRepository repo(int Function(String academy, Map body) answer) =>
        CheckinRepository(
          ApiClient(
            client: MockClient(
              (r) async => http.Response(
                '{}',
                answer(
                  r.url.queryParameters['academy_id']!,
                  jsonDecode(r.body) as Map,
                ),
              ),
            ),
          ),
        );

    Future<void> hold(String academy, int energy) => OfflineQueue.add({
      'academy_id': academy,
      'body': {'energy': energy},
    });

    test('go out in order, each to its own academy', () async {
      await hold('first', 1);
      await hold('second', 2);
      final seen = <(String, Object?)>[];
      final sent = await repo((a, b) {
        seen.add((a, b['energy']));
        return 200;
      }).flush('other');
      expect(sent, 2);
      expect(seen, [('first', 1), ('second', 2)]);
      expect(await OfflineQueue.length, 0);
    });

    test(
      'stay when the server is down, and go when refused for good',
      () async {
        await hold('a', 1);
        expect(await repo((_, _) => 500).flush('a'), 0);
        expect(await OfflineQueue.length, 1);
        expect(await repo((_, _) => 422).flush('a'), 0);
        expect(await OfflineQueue.length, 0);
      },
    );
  });

  group('athlete profile', () {
    test('age turns over on the birthday', () {
      final born = DateTime(2010, 6, 15);
      expect(ageOn(born, DateTime(2026, 6, 14)), 15);
      expect(ageOn(born, DateTime(2026, 6, 15)), 16);
    });

    test('phone numbers and emails', () {
      expect(isPhone('+91 98765 43210'), isTrue);
      expect(isPhone('98765'), isFalse);
      expect(isPhone('98765abcde'), isFalse);
      expect(isEmail('a@b.in'), isTrue);
      expect(isEmail('a@b'), isFalse);
    });

    test('a coach-made row counts as partly filled in', () {
      final p = AthleteProfile.of({
        'name': 'Asha Rane',
        'age': '14',
        'parent_phone': '9876543210',
      });
      expect(p.isMinor, isTrue);
      expect(p.missing, contains('Photo'));
      expect(p.missing, isNot(contains('Phone number')));
      expect(p.completion, 2 / 8);
    });
  });
}
