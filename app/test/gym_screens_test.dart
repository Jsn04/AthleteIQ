import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/features/auth/application/auth_providers.dart';
import 'package:athleteiq/features/auth/data/session.dart';
import 'package:athleteiq/features/gym/application/gym_providers.dart';
import 'package:athleteiq/features/gym/data/gym_session.dart';
import 'package:athleteiq/features/gym/presentation/floor_screen.dart';
import 'package:athleteiq/features/gym/presentation/training_log_screen.dart';
import 'package:athleteiq/features/squad/application/squad_providers.dart';
import 'package:athleteiq/features/squad/data/squad_member.dart';

class _GymSession extends SessionNotifier {
  @override
  Session? build() => const Session(
    academyId: 'a1',
    academyName: 'Iron House',
    academyType: 'gym',
    role: 'coach',
  );
}

final _members = <SquadMember>[
  const SquadMember(
    id: '1',
    name: 'Ravi Kumar',
    sport: 'Other',
    checkedInToday: true,
  ),
  const SquadMember(id: '2', name: 'Meera Shah', sport: 'Other'),
];

final _sessions = [
  GymSession(
    memberName: 'Ravi Kumar',
    muscleGroups: const ['Chest', 'Back'],
    workoutType: 'Strength',
    durationMinutes: 45,
    intensity: 'Intense',
    progression: 'Heavier',
    goalProgress: 'On Track',
    notes: 'Up 5kg on bench',
    loggedAt: DateTime.now(),
  ),
];

Widget host(
  Widget screen, {
  List<GymSession> sessions = const [],
}) => ProviderScope(
  overrides: [
    sessionProvider.overrideWith(_GymSession.new),
    squadProvider.overrideWith((ref) => Stream.value(_members)),
    gymSessionsProvider.overrideWith((ref) async => sessions),
    attendanceProvider.overrideWith((ref) async => {'meera shah': 'absent'}),
  ],
  child: MaterialApp(
    theme: AppTheme.dark(),
    home: MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: screen,
    ),
  ),
);

void main() {
  testWidgets('the floor draws its stats and members', (tester) async {
    await tester.pumpWidget(host(const FloorScreen(), sessions: _sessions));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('Meera Shah'), findsOneWidget);
    expect(find.text('Members'), findsWidgets);
    // Two on the roster, one marked absent, one session logged today.
    expect(find.text('2'), findsWidgets);
    expect(find.text('Absent'), findsOneWidget);
    expect(find.text('Logged'), findsOneWidget);
  });

  testWidgets('a member with no session says so', (tester) async {
    await tester.pumpWidget(host(const FloorScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('No sessions logged yet'), findsNWidgets(2));
  });

  testWidgets('the floor with no members offers the next step', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_GymSession.new),
          squadProvider.overrideWith(
            (ref) => Stream.value(const <SquadMember>[]),
          ),
          gymSessionsProvider.overrideWith((ref) async => const []),
          attendanceProvider.overrideWith((ref) async => const {}),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const MediaQuery(
            data: MediaQueryData(size: Size(390, 844), disableAnimations: true),
            child: FloorScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('No members yet'), findsOneWidget);
  });

  testWidgets('the training log lists a session with its pills', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(const TrainingLogScreen(), sessions: _sessions),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Ravi Kumar'), findsWidgets);
    // Sentence case: the pills show the stored words as written.
    expect(find.text('Intense'), findsOneWidget);
    expect(find.text('Heavier'), findsOneWidget);
    expect(find.text('On Track'), findsOneWidget);
    expect(find.text('Up 5kg on bench'), findsOneWidget);
    expect(find.textContaining('Chest, Back'), findsOneWidget);
  });

  testWidgets('an empty training log says what fills it', (tester) async {
    await tester.pumpWidget(host(const TrainingLogScreen()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Nothing logged yet'), findsOneWidget);
  });
}
