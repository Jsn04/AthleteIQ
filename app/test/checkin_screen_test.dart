import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/features/athlete/application/athlete_providers.dart';
import 'package:athleteiq/features/auth/application/auth_providers.dart';
import 'package:athleteiq/features/auth/data/session.dart';
import 'package:athleteiq/features/checkin/application/checkin_providers.dart';
import 'package:athleteiq/features/checkin/presentation/checkin_screen.dart';

class _Athlete extends SessionNotifier {
  @override
  Session? build() => const Session(
    academyId: 'a1',
    academyName: 'Team Extreme',
    role: 'athlete',
    athleteName: 'Jinesh Nanal',
    sport: 'Skating',
  );
}

String _stamp(DateTime d) => d.toUtc().toIso8601String();

MyStatus _status({required bool checkedInToday}) {
  final now = DateTime.now();
  return MyStatus(
    insights: const {
      'score': 72,
      'athlete_message': 'Keep pushing forward.',
      'risk': 'green',
    },
    risk: const {},
    history: [
      if (checkedInToday)
        {
          'created_at': _stamp(now),
          'energy': 8,
          'sleep': 4,
          'soreness': 5,
          'mood': 5,
        },
      {
        'created_at': _stamp(now.subtract(const Duration(days: 1))),
        'energy': 6,
        'sleep': 5,
        'soreness': 5,
        'mood': 5,
      },
    ],
  );
}

Widget _host({required bool done, double textScale = 1}) => ProviderScope(
  overrides: [
    sessionProvider.overrideWith(_Athlete.new),
    doneTodayProvider.overrideWith((ref) async => done),
    myStatusProvider.overrideWith((ref) async => _status(checkedInToday: done)),
  ],
  child: MaterialApp(
    theme: AppTheme.dark(),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 740),
        disableAnimations: true,
        textScaler: TextScaler.linear(textScale),
      ),
      child: const CheckInScreen(),
    ),
  ),
);

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets('the form fits 360x740 at ${scale}x text', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_host(done: false, textScale: scale));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Daily check-in'), findsOneWidget);
      expect(find.byType(Slider), findsNWidgets(4));
      // Pinned: always on screen, whatever the scroll position.
      expect(find.text('Submit check-in'), findsOneWidget);
      expect(
        tester.getRect(find.text('Submit check-in')).bottom,
        lessThanOrEqualTo(740),
      );
    });
  }

  testWidgets('four sliders and the notes need only a small scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(done: false));
    await tester.pumpAndSettle();

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    expect(scrollable.position.maxScrollExtent, lessThan(260));
  });

  testWidgets('already checked in today opens on the result, with Edit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(done: true));
    await tester.pumpAndSettle();

    expect(find.text('Submitted!'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    expect(find.text("Edit today's check-in"), findsOneWidget);
    expect(find.byType(Slider), findsNothing);

    await tester.tap(find.text("Edit today's check-in"));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNWidgets(4));
    // Opens with what they sent, not the defaults.
    expect(find.text('8/10', findRichText: true), findsOneWidget);
  });
}
