import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/constants/metrics.dart';
import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/features/auth/domain/coach_access.dart';
import 'package:athleteiq/features/auth/presentation/widgets/password_sheet.dart';
import 'package:athleteiq/features/checkin/presentation/done_screen.dart';
import 'package:athleteiq/features/checkin/presentation/widgets/metric_slider_card.dart';

Widget _app(Widget home) => MaterialApp(
  theme: AppTheme.dark(),
  home: Scaffold(body: home),
);

void main() {
  group('password sheet', () {
    Future<void> openOn360x640(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      // The keyboard, open.
      tester.view.viewInsets = const FakeViewPadding(bottom: 270);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showPasswordSheet(
                  context,
                  title: 'Enter your password',
                  helper: 'Your coach gives you this password.',
                  verify: (_) async => 'Invalid password. Try again.',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('fits a 360x640 phone with the keyboard up', (tester) async {
      await openOn360x640(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Enter your password'), findsOneWidget);
      expect(find.text('Your coach gives you this password.'), findsOneWidget);

      // The field keeps at least 20 px from both screen edges.
      final field = tester.getRect(find.byType(TextField));
      expect(field.left, greaterThanOrEqualTo(20));
      expect(360 - field.right, greaterThanOrEqualTo(20));

      // And the button is above the keyboard, not under it.
      final button = tester.getRect(find.text('Continue'));
      expect(button.bottom, lessThanOrEqualTo(640 - 270));
    });

    testWidgets('a wrong password shows inline, still without overflow', (
      tester,
    ) async {
      await openOn360x640(tester);
      await tester.enterText(find.byType(TextField), 'nope');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Invalid password. Try again.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final button = tester.getRect(find.text('Continue'));
      expect(button.bottom, lessThanOrEqualTo(640 - 270));
    });

    testWidgets('there is one drag handle, not two', (tester) async {
      await openOn360x640(tester);
      expect(find.byType(BottomSheet), findsOneWidget);
      // The sheet's own 38x4 handle is the only one.
      final handles = find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.constraints?.maxWidth == 38 &&
            w.constraints?.maxHeight == 4,
      );
      expect(handles, findsOneWidget);
    });
  });

  group('coach password', () {
    test('accepts the admin password however the keyboard cased it', () {
      expect(CoachAccess.allows('admin123'), isTrue);
      expect(CoachAccess.allows('  Admin123 '), isTrue);
    });

    test('refuses everything else', () {
      expect(CoachAccess.allows(''), isFalse);
      expect(CoachAccess.allows('admin'), isFalse);
      expect(CoachAccess.allows('jineshn123'), isFalse);
    });
  });

  group('check-in sliders', () {
    testWidgets('snap to whole numbers from 1 to 10', (tester) async {
      var value = 5;
      final seen = <int>[];
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => MetricSliderCard(
              metric: Metric.all.first,
              value: value,
              onChanged: (v) {
                seen.add(v);
                setState(() => value = v);
              },
            ),
          ),
        ),
      );

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.min, 1);
      expect(slider.max, 10);
      expect(slider.divisions, 9);

      // Drag the whole way each direction.
      final rect = tester.getRect(find.byType(Slider));
      final g = await tester.startGesture(rect.center);
      await g.moveTo(Offset(rect.right + 40, rect.center.dy));
      await tester.pump();
      expect(value, 10);
      await g.moveTo(Offset(rect.left - 40, rect.center.dy));
      await tester.pump();
      expect(value, 1);
      await g.up();

      expect(seen, isNotEmpty);
      expect(seen.every((v) => v >= 1 && v <= 10), isTrue);
      expect(find.text('1/10', findRichText: true), findsOneWidget);
    });

    testWidgets('shows the label, the value and Low / High', (tester) async {
      await tester.pumpWidget(
        _app(
          MetricSliderCard(metric: Metric.all[1], value: 8, onChanged: (_) {}),
        ),
      );
      expect(find.text('Sleep level'), findsOneWidget);
      expect(find.text('8/10', findRichText: true), findsOneWidget);
      expect(find.text('LOW'), findsOneWidget);
      expect(find.text('HIGH'), findsOneWidget);
    });
  });

  group('check-in result', () {
    test('labels the change against the last check-in', () {
      expect(checkinChange(8, 6).text, '+2');
      expect(checkinChange(8, 6).kind, ChangeKind.up);
      expect(checkinChange(4, 5).text, '−1');
      expect(checkinChange(4, 5).kind, ChangeKind.down);
      expect(checkinChange(5, 5).text, '0');
      expect(checkinChange(5, 5).kind, ChangeKind.same);
      expect(checkinChange(5, null).text, 'First sync');
      expect(checkinChange(5, null).kind, ChangeKind.first);
    });

    testWidgets('shows today, the changes and the coach note', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          CheckinResultView(
            firstName: 'Jinesh',
            today: const {'energy': 8, 'sleep': 4, 'soreness': 5, 'mood': 5},
            previous: const {'energy': 6, 'sleep': 5, 'soreness': 5, 'mood': 5},
            aiMessage: 'Keep going.',
            onDone: () {},
            onEdit: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Submitted!'), findsOneWidget);
      expect(find.text('+2'), findsOneWidget);
      expect(find.text('−1'), findsOneWidget);
      expect(find.text('0'), findsNWidgets(2));
      expect(find.text('"Keep going."'), findsOneWidget);
      expect(find.text("Edit today's check-in"), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('says First sync on every row with no history', (tester) async {
      await tester.pumpWidget(
        _app(
          CheckinResultView(
            firstName: '',
            today: const {'energy': 5, 'sleep': 5, 'soreness': 5, 'mood': 5},
            previous: null,
            onDone: () {},
          ),
        ),
      );
      expect(find.text('First sync'), findsNWidgets(4));
      expect(find.text("Edit today's check-in"), findsNothing);
    });
  });
}
