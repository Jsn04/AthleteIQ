import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/ui/kit.dart';
import 'package:athleteiq/core/ui/score_ring.dart';
import 'package:athleteiq/core/ui/trend_chart.dart';
import 'package:athleteiq/features/checkin/presentation/widgets/rating_page.dart';
import 'package:athleteiq/features/squad/presentation/widgets/athlete_card.dart';
import 'package:athleteiq/features/squad/presentation/widgets/profile_charts.dart';

import 'support/app.dart';
import 'support/fake_api.dart';

/// Things that answer to a finger.
void main() {
  setUpAll(loadFonts);
  setUp(() => ScoreRing.opened.value = null);

  Future<void> tap(WidgetTester tester, Finder what, [int frames = 12]) async {
    await tester.tap(what.hitTestable().first);
    await play(tester, frames);
    expect(tester.takeException(), isNull);
  }

  for (final (tag, look, size, text, still) in [
    ('dark', ThemeMode.dark, const Size(390, 844), 1.0, false),
    ('light', ThemeMode.light, const Size(390, 844), 1.0, false),
    ('small', ThemeMode.dark, const Size(320, 640), 1.4, false),
    ('still', ThemeMode.dark, const Size(390, 844), 1.0, true),
  ]) {
    testWidgets('athlete: a rating and a day open, $tag', (tester) async {
      await openApp(
        tester,
        api: FakeApi(),
        stored: signedIn('athlete'),
        look: look,
        size: size,
        text: text,
        still: still,
      );
      final page = find.byType(CustomScrollView).hitTestable().first;
      await tester.drag(page, const Offset(0, -420));
      await play(tester, 14);
      await shot(tester, 'touch_today_$tag');
      await tester.ensureVisible(find.text('Sleep').first);
      await play(tester, 6);
      await tap(tester, find.text('Sleep'));
      expect(find.byType(TrendChart), findsOneWidget);
      await tester.drag(find.byType(TrendChart), const Offset(-60, 0));
      await play(tester, 4);
      expect(tester.takeException(), isNull);
      await shot(tester, 'touch_metric_$tag');
      await tester.tapAt(const Offset(20, 40));
      await play(tester, 10);
      expect(find.byType(TrendChart), findsNothing);

      final day = find.bySemanticsLabel(RegExp(r'day, checked in$')).last;
      await tester.ensureVisible(day);
      await play(tester, 6);
      await tap(tester, day);
      await shot(tester, 'touch_day_$tag');
      expect(find.text('Mood'), findsNWidgets(2));
      await tap(tester, day);
      expect(find.text('Mood'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('coach: the ring flies, the line reads, $tag', (tester) async {
      await openApp(
        tester,
        api: FakeApi(),
        stored: {...signedIn('coach'), 'coach_sport': 'Skating'},
        look: look,
        size: size,
        text: text,
        still: still,
      );
      await shot(tester, 'touch_home_$tag');
      // The count opens the people behind it.
      // The counts agree with the list under them.
      expect(find.text('Low risk'), findsOneWidget);
      expect(find.text('Absent'), findsNothing);
      await tap(tester, find.text('High risk'));
      expect(find.text('Tap a name to open their page.'), findsOneWidget);
      await shot(tester, 'touch_people_$tag');
      await tester.tapAt(const Offset(20, 40));
      await play(tester, 10);

      // The rest of the home page, down to its links.
      final home = find.byType(CustomScrollView).hitTestable().first;
      await tester.drag(home, const Offset(0, -430));
      await play(tester, 16);
      await shot(tester, 'dash_mid_$tag');
      await tester.drag(home, const Offset(0, -900));
      await play(tester, 16);
      await shot(tester, 'dash_end_$tag');
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('All athletes'));
      await play(tester, 6);
      await tap(tester, find.text('All athletes'), 24);
      await shot(tester, 'dash_athletes_$tag');

      final row = find
          .descendant(
            of: find.byType(AthleteCard),
            matching: find.text('Asha Rane'),
          )
          .hitTestable();
      final list = find.byType(CustomScrollView).hitTestable().first;
      for (var i = 0; i < 20 && row.evaluate().isEmpty; i++) {
        await tester.drag(list, const Offset(0, -110));
        await play(tester, 6);
      }
      await play(tester, 14);
      await shot(tester, 'touch_card_$tag');
      await tester.tap(row.first);
      await tester.pump();
      for (var i = 0; i < 9; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull);
      await shot(tester, 'touch_flight_$tag');
      await play(tester, 24);
      expect(find.byType(ReadinessSpark), findsOneWidget);
      expect(find.text('Slide along the line to see each day'), findsOneWidget);
      await tester.drag(find.byType(ReadinessSpark), const Offset(-40, 0));
      await play(tester, 4);
      expect(find.text('Slide along the line to see each day'), findsNothing);
      await shot(tester, 'touch_spark_$tag');

      await tester.ensureVisible(find.byType(WellnessBars));
      await play(tester, 12);
      await shot(tester, 'touch_badge_$tag');
      await tap(
        tester,
        find.descendant(
          of: find.byType(WellnessBars),
          matching: find.text('Sleep'),
        ),
      );
      expect(find.byType(SheetHeader), findsOneWidget);
      await tester.tapAt(const Offset(20, 40));
      await play(tester, 10);
      await tap(tester, find.bySemanticsLabel('Back'), 24);
      expect(find.byType(ReadinessSpark), findsNothing);
      await closeApp(tester);
    });

    testWidgets('the answers become the score, $tag', (tester) async {
      await openApp(
        tester,
        api: FakeApi(),
        stored: signedIn('athlete'),
        look: look,
        size: size,
        text: text,
        still: still,
      );
      final start = find.text('Check in now');
      await tester.ensureVisible(start);
      await play(tester, 4);
      await tap(tester, start, 20);
      for (var i = 0; i < 4; i++) {
        // On a small phone with large text the slider starts below the fold.
        await tester.ensureVisible(find.byType(RatingSlider).at(0));
        await play(tester, 4);
        final slider = tester.getRect(find.byType(RatingSlider).hitTestable());
        await tester.tapAt(slider.centerRight - const Offset(60, 0));
        await play(tester, 8);
        await tap(tester, find.text('Next'), 16);
      }
      await tester.tap(find.text('Send check-in'));
      for (var i = 0; i < 18; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await shot(tester, 'touch_reveal_a_$tag');
      await play(tester, 4);
      await shot(tester, 'touch_reveal_b_$tag');
      await play(tester, 40);
      expect(tester.takeException(), isNull);
      await shot(tester, 'touch_reveal_c_$tag');
      expect(
        find.bySemanticsLabel('Ready to train: 64 out of 100'),
        findsOneWidget,
      );
      await closeApp(tester);
    });
  }
}
