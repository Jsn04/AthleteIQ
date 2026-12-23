import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:athleteiq/core/ui/tab_shell.dart';
import 'package:athleteiq/features/mindlab/application/mindlab_progress.dart';
import 'package:athleteiq/features/mindlab/data/exercises.dart';
import 'package:athleteiq/features/mindlab/presentation/mindlab_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

MindSession _at(DateTime at, {int seconds = 60}) =>
    MindSession(at: at, exerciseId: 'box', seconds: seconds);

Exercise _byId(String id) => exercises.firstWhere((e) => e.id == id);

void main() {
  group('MindStats', () {
    // Thursday 17 Dec 2026, evening.
    final now = DateTime(2026, 12, 17, 19);

    test('counts days in a row, up to today', () {
      final s = MindStats.from([
        _at(DateTime(2026, 12, 14, 8)),
        _at(DateTime(2026, 12, 15, 8)),
        _at(DateTime(2026, 12, 16, 8)),
        _at(DateTime(2026, 12, 16, 21)),
        _at(DateTime(2026, 12, 17, 7)),
      ], now);
      expect(s.streak, 4);
      expect(s.doneToday, isTrue);
      expect(s.sessions, 5);
    });

    test('keeps yesterday\'s streak until today is over', () {
      final s = MindStats.from([
        _at(DateTime(2026, 12, 15, 8)),
        _at(DateTime(2026, 12, 16, 8)),
      ], now);
      expect(s.streak, 2);
      expect(s.doneToday, isFalse);
    });

    test('a missed day starts again', () {
      final s = MindStats.from([
        _at(DateTime(2026, 12, 13, 8)),
        _at(DateTime(2026, 12, 15, 8)),
      ], now);
      expect(s.streak, 0);
    });

    test('minutes count from Monday', () {
      final s = MindStats.from([
        _at(DateTime(2026, 12, 13, 8), seconds: 600), // last Sunday
        _at(DateTime(2026, 12, 14, 8), seconds: 180), // Monday
        _at(DateTime(2026, 12, 17, 8), seconds: 120),
      ], now);
      expect(s.minutesThisWeek, 5);
    });

    test('sessions survive a round trip, mood included', () {
      final s = _at(DateTime(2026, 12, 17, 8)).withMood(4);
      final back = MindSession.fromJson(s.toJson())!;
      expect(back.at, s.at);
      expect(back.mood, 4);
      expect(MindSession.fromJson({'at': 'x'}), isNull);
    });
  });

  group('exercises', () {
    test('show their pattern and change length', () {
      final box = _byId('box');
      expect(box.pattern, '4 · 4 · 4 · 4');
      expect(_byId('478').pattern, '4 · 7 · 8');
      expect(_byId('bodyscan').pattern, isEmpty);
      final short = box.withLength(SessionLength.short);
      expect(short.rounds, 3);
      expect(short.totalSeconds, 48);
      expect(box.withLength(SessionLength.long).rounds, 10);
      // The guided ones have one length.
      final scan = _byId('bodyscan');
      expect(scan.withLength(SessionLength.short), same(scan));
    });

    test('every exercise helps with something', () {
      for (final e in exercises) {
        expect(e.goals, isNotEmpty, reason: e.id);
      }
    });

    test('every exercise has its own music, bundled', () {
      final assets = File('pubspec.yaml').readAsStringSync();
      expect(assets, contains('- assets/mindlab/music/'));
      final titles = <String>{};
      for (final e in exercises) {
        expect(
          File('assets/${e.musicAsset}').existsSync(),
          isTrue,
          reason: e.id,
        );
        expect(e.musicAsset, 'mindlab/music/${e.id}.mp3');
        titles.add(e.track.title);
      }
      expect(titles, hasLength(exercises.length));
    });

    test('every spoken step has its recording, bundled', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('- assets/mindlab/voice/'),
      );
      for (final e in exercises.where((e) => e.voice)) {
        for (var i = 0; i < e.phases.length; i++) {
          expect(
            File('assets/${e.voiceClip(i)}').existsSync(),
            isTrue,
            reason: '${e.id} step ${i + 1}',
          );
        }
        expect(
          File('assets/${e.voiceClip(e.phases.length)}').existsSync(),
          isFalse,
          reason: '${e.id}: a recording for a step that no longer exists',
        );
      }
    });
  });

  group('MindLab screen', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      immersive.value = false;
    });

    Future<MindProgress> pumpLab(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(1080, 2340)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final progress = MindProgress();
      addTearDown(progress.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => MindLabScreen(progress: progress),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      return progress;
    }

    testWidgets('goal chips filter the exercises', (tester) async {
      await pumpLab(tester);
      expect(find.text('4-7-8 breathing'), findsOneWidget);
      await tester.ensureVisible(find.text('Focus', skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Focus'));
      await tester.pumpAndSettle();
      expect(find.text('4-7-8 breathing'), findsNothing);
      expect(find.text('Box breathing'), findsOneWidget);
      // The chips scroll sideways; 'Competition day' is a longer label than
      // SAP's 'Race day', so 'All' has scrolled out of reach. Drag it back.
      await tester.drag(find.text('Focus'), const Offset(900, 0));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('All', skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('4-7-8 breathing'), findsOneWidget);
    });

    testWidgets('a short session pauses, finishes, and is counted', (
      tester,
    ) async {
      final progress = await pumpLab(tester);
      expect(
        find.text('A few minutes a day builds a calm, focused mind.'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Physiological sigh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Physiological sigh'));
      await tester.pumpAndSettle();
      expect(find.text('Begin'), findsOneWidget);
      await tester.tap(find.text('Short'));
      await tester.pumpAndSettle();
      expect(find.text('30s · 3 rounds'), findsOneWidget);
      await tester.tap(find.text('Begin'));
      await tester.pump();
      expect(immersive.value, isTrue);

      // Through the 3-2-1 into the first breath.
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Inhale deeply'), findsOneWidget);
      expect(find.text('Round 1 of 3'), findsOneWidget);

      // Paused, the clock stands still.
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Paused'), findsOneWidget);
      await tester.pump(const Duration(seconds: 20));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Round 1 of 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Resume'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byTooltip('Pause'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Paused'), findsNothing);

      // Run to the end.
      for (var i = 0; i < 32; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpAndSettle();
      expect(find.text('Session complete'), findsOneWidget);
      expect(immersive.value, isFalse);
      expect(progress.sessions, hasLength(1));
      expect(progress.sessions.single.exerciseId, 'sigh');
      expect(progress.sessions.single.seconds, 30);
      expect(find.text('day streak'), findsOneWidget);

      // How it felt is saved with the session.
      await tester.tap(find.text('Calm'));
      await tester.pumpAndSettle();
      expect(progress.sessions.single.mood, 4);
      expect(
        find.text('Remember this feeling on competition day.'),
        findsOneWidget,
      );

      // Back on the page, the streak has started.
      await tester.tap(find.text('Try another'));
      await tester.pumpAndSettle();
      expect(find.text('Done for today. Nice work.'), findsOneWidget);
      final saved = (await SharedPreferences.getInstance()).getString(
        'mindlab_sessions',
      );
      expect(saved, contains('"mood":4'));
    });

    testWidgets('the music and voice switches are remembered', (tester) async {
      await pumpLab(tester);
      await tester.tap(find.byTooltip('Turn music off'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Turn voice off'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('mindlab.music'), isFalse);
      expect(prefs.getBool('mindlab.voice'), isFalse);
    });

    testWidgets('saved switches are applied when the page opens', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'mindlab.music': false,
        'mindlab.voice': false,
      });
      await pumpLab(tester);
      expect(find.byTooltip('Turn music on'), findsOneWidget);
      expect(find.byTooltip('Turn voice on'), findsOneWidget);
    });
  });

  group('wording for every sport', () {
    test('no exercise mentions skating, the rink or racing', () {
      final words = RegExp(
        r'skat|rink|\brac(e|es|ed|ing)\b|wheel|helmet|stride',
        caseSensitive: false,
      );
      for (final e in exercises) {
        final text = [
          e.name,
          e.description,
          for (final ph in e.phases) ph.label,
          for (final g in e.goals) g.label,
        ].join(' ');
        expect(words.hasMatch(text), isFalse, reason: e.id);
      }
    });

    test('the goal and exercise are named for competition', () {
      expect(MindGoal.values.map((g) => g.label), contains('Competition day'));
      expect(
        exercises.map((e) => e.name),
        contains('Pre-competition visualisation'),
      );
    });
  });
}
