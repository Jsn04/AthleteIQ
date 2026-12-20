import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/core/widgets/controls.dart';
import 'package:athleteiq/core/widgets/empty_state.dart';
import 'package:athleteiq/core/widgets/states.dart';
import 'package:athleteiq/core/widgets/ui_kit.dart';

/// Wraps a widget in just enough app to render: the real theme, so a test
/// fails if a token is removed, and a Scaffold so Material widgets find
/// their ancestors.
Widget host(Widget child) => MaterialApp(
  theme: AppTheme.dark(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('EmptyState', () {
    testWidgets('shows the title, the message and the action', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        host(
          EmptyState(
            icon: Icons.group_outlined,
            title: 'No athletes yet',
            message: 'Add your first athlete to start tracking readiness.',
            action: PrimaryButton(
              label: 'Add athlete',
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('No athletes yet'), findsOneWidget);
      expect(
        find.text('Add your first athlete to start tracking readiness.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Add athlete'));
      expect(tapped, isTrue);
    });

    testWidgets('works with no message and no action', (tester) async {
      await tester.pumpWidget(
        host(const EmptyState(icon: Icons.inbox_rounded, title: 'All clear')),
      );
      expect(find.text('All clear'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('ErrorState', () {
    testWidgets('defaults say what to do, not what broke', (tester) async {
      await tester.pumpWidget(host(const ErrorState()));
      expect(find.text('Could not load this'), findsOneWidget);
      expect(
        find.text('Check your internet connection and try again.'),
        findsOneWidget,
      );
    });

    testWidgets('offers Try again only when it can retry', (tester) async {
      await tester.pumpWidget(host(const ErrorState()));
      expect(find.text('Try again'), findsNothing);

      var retried = 0;
      await tester.pumpWidget(host(ErrorState(onRetry: () async => retried++)));
      expect(find.text('Try again'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(retried, 1);
    });
  });

  group('StatusPill', () {
    testWidgets('never relies on colour alone', (tester) async {
      await tester.pumpWidget(host(const StatusPill('Ready')));
      // The word carries the status; the dot only tints it. Sentence
      // case now -- ten-point capitals read as shouting in a list.
      expect(find.text('Ready'), findsOneWidget);
    });

    testWidgets('normalises whatever case the caller passes', (tester) async {
      await tester.pumpWidget(host(const StatusPill('HOLD BACK')));
      expect(find.text('Hold back'), findsOneWidget);
    });

    testWidgets('maps each status to its own colour', (tester) async {
      Color colourOf(String status) => StatusPill.statusColour(status);

      expect(colourOf('ready'), AppColors.success);
      expect(colourOf('MANAGE'), AppColors.warning);
      expect(colourOf('Hold back'), AppColors.danger);
      expect(colourOf('present'), AppColors.success);
      expect(colourOf('out'), AppColors.warning);
    });

    testWidgets('an unknown status reads as unknown, not as bad', (
      tester,
    ) async {
      expect(StatusPill.statusColour('banana'), AppColors.inkFaint);
      expect(StatusPill.statusColour(''), AppColors.inkFaint);
    });

    testWidgets('shows a dot, never an icon', (tester) async {
      await tester.pumpWidget(host(const StatusPill('Ready', compact: true)));
      expect(find.text('Ready'), findsOneWidget);
      expect(find.byType(Icon), findsNothing);
    });
  });

  group('BusyButton', () {
    testWidgets('refuses a second tap while the first is running', (
      tester,
    ) async {
      var calls = 0;
      final gate = Completer<void>();
      await tester.pumpWidget(
        host(
          BusyButton(
            label: 'Log session',
            onPressed: () async {
              calls++;
              await gate.future;
            },
          ),
        ),
      );

      await tester.tap(find.byType(BusyButton));
      await tester.pump();
      expect(calls, 1);

      // The impatient second and third taps.
      await tester.tap(find.byType(BusyButton), warnIfMissed: false);
      await tester.pump();
      await tester.tap(find.byType(BusyButton), warnIfMissed: false);
      await tester.pump();
      expect(calls, 1, reason: 'a busy button must not submit twice');

      gate.complete();
      await tester.pumpAndSettle();

      // And it is usable again once the work finishes.
      await tester.tap(find.byType(BusyButton));
      await tester.pump();
      expect(calls, 2);
    });

    testWidgets('clears its busy state when the action throws', (tester) async {
      var calls = 0;
      var gate = Completer<void>();
      await tester.pumpWidget(
        host(
          BusyButton(
            label: 'Save',
            errorMessage: 'Saving failed. Check your connection.',
            onPressed: () async {
              calls++;
              await gate.future;
            },
          ),
        ),
      );

      await tester.tap(find.byType(BusyButton));
      await tester.pump();
      expect(calls, 1);

      // The request fails, the way a request fails: later, and off the
      // gesture's stack.
      gate.completeError(Exception('network'));
      await tester.pumpAndSettle();

      // The coach is told, rather than the failure vanishing.
      expect(
        find.text('Saving failed. Check your connection.'),
        findsOneWidget,
      );

      gate = Completer<void>()..complete();
      await tester.tap(find.byType(BusyButton));
      await tester.pump();
      expect(calls, 2, reason: 'a failed action must not jam the button');
    });

    testWidgets('does nothing while disabled', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        host(
          BusyButton(
            label: 'Send',
            enabled: false,
            onPressed: () async => calls++,
          ),
        ),
      );
      await tester.tap(find.byType(BusyButton), warnIfMissed: false);
      await tester.pump();
      expect(calls, 0);
    });
  });

  group('Skeleton', () {
    testWidgets('renders and animates without throwing', (tester) async {
      await tester.pumpWidget(host(const SkeletonRows(count: 3)));
      expect(find.byType(SkeletonRow), findsNWidgets(3));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      // Let the repeating controller stop before the test ends.
      await tester.pumpWidget(host(const SizedBox()));
    });
  });

  group('PrimaryButton', () {
    testWidgets('shows a spinner in place of the label when busy', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(PrimaryButton(label: 'Log session', busy: true, onTap: () {})),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // The label goes, rather than sitting beside the spinner: a button
      // that keeps its text while spinning still reads as tappable.
      expect(find.text('Log session'), findsNothing);
    });

    testWidgets('a busy button ignores a tap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        host(
          PrimaryButton(label: 'Log session', busy: true, onTap: () => taps++),
        ),
      );
      await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
      await tester.pump();
      expect(taps, 0);
    });

    testWidgets('carries no gradient, border or shadow', (tester) async {
      await tester.pumpWidget(
        host(PrimaryButton(label: 'Sign in', onTap: () {})),
      );
      // Nothing in the button paints a decoration of its own -- the fill
      // comes from the theme's FilledButton, flat and unshadowed.
      for (final box in tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(PrimaryButton),
          matching: find.byType(DecoratedBox),
        ),
      )) {
        final d = box.decoration;
        if (d is BoxDecoration) {
          expect(d.gradient, isNull);
          expect(d.boxShadow, anyOf(isNull, isEmpty));
          expect(d.border, isNull);
        }
      }
    });
  });
}
