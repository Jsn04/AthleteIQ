import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/network/api_client.dart';
import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/features/auth/application/auth_providers.dart';
import 'package:athleteiq/features/auth/data/auth_repository.dart';
import 'package:athleteiq/features/auth/data/session.dart';
import 'package:athleteiq/features/auth/presentation/login_screen.dart';

/// Signs nobody in: every attempt comes back as a wrong password, which is
/// the case the sheet has to survive without closing.
class _RejectingRepo extends AuthRepository {
  _RejectingRepo() : super(ApiClient());

  @override
  Future<Session> academyLogin(String emailOrName, String password) =>
      Future.error(ApiException('That password doesn\'t match this academy'));
}

Widget app() => ProviderScope(
  overrides: [
    authRepositoryProvider.overrideWithValue(_RejectingRepo()),
    // Keep the landing page off the network: it otherwise asks the real
    // backend whether it is up and how many academies exist.
    backendHealthProvider.overrideWith((ref) async => true),
    platformCountsProvider.overrideWith((ref) async => null),
  ],
  child: MaterialApp(
    theme: AppTheme.dark(),
    // Reduce-motion on. The ticker and the carousel loop forever
    // otherwise, and pumpAndSettle would never return. It also exercises
    // the stillness path the brief asks for: nothing auto-moves.
    home: MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: const LoginScreen(),
    ),
  ),
);

void main() {
  testWidgets('landing page builds, with no form on it', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 1));

    // The headline is a RichText, so match the tagline beneath it instead.
    expect(find.textContaining('Full squad wellness'), findsOneWidget);
    // Twice: the pinned footer button and the compact bar's text button,
    // which is in the tree but transparent until the page scrolls.
    expect(find.text('Sign in'), findsNWidgets(2));
    // The whole point of the rebuild: no text fields on the main page.
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('Sign in opens the sheet', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byKey(const Key('landing-sign-in')));
    await tester.pumpAndSettle();

    // Twice: the tab in the switch and the form's own title.
    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.text('Email or academy name'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });

  testWidgets('the sheet switches tabs', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('landing-sign-in')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New academy'));
    await tester.pumpAndSettle();

    expect(find.text('START A 14-DAY TRIAL'), findsOneWidget);
    expect(find.text('Academy name'), findsOneWidget);
    expect(find.text('What do you run?'), findsOneWidget);
  });

  testWidgets('a failed sign-in keeps the sheet open and shows why', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('landing-sign-in')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Team Extreme');
    await tester.enterText(find.byType(TextFormField).last, 'wrong-password');
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('match this academy'), findsOneWidget);
    // Still open, and what was typed is still there to correct.
    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.text('Team Extreme'), findsOneWidget);
  });
}
