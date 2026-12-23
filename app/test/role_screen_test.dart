import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/features/auth/application/auth_providers.dart';
import 'package:athleteiq/features/auth/data/session.dart';
import 'package:athleteiq/features/auth/presentation/role_screen.dart';

class _Signed extends SessionNotifier {
  @override
  Session? build() =>
      const Session(academyId: 'a1', academyName: 'Team Extreme');
}

Widget _host() => ProviderScope(
  overrides: [sessionProvider.overrideWith(_Signed.new)],
  child: MaterialApp(
    theme: AppTheme.dark(),
    home: MediaQuery(
      data: const MediaQueryData(size: Size(360, 740), disableAnimations: true),
      child: const RoleScreen(),
    ),
  ),
);

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('role cards read in sentence case with plain icons', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();
    expect(find.text("I'm the coach"), findsOneWidget);
    expect(find.text("I'm an athlete"), findsOneWidget);
    expect(find.byIcon(Icons.groups_rounded), findsOneWidget);
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    expect(find.byIcon(Icons.insights_rounded), findsNothing);
  });

  testWidgets('tapping a role opens a single sheet', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text("I'm an athlete"));
    await tester.pumpAndSettle();

    // Counting offstage routes too: a second sheet would sit under the
    // first, invisible but still stacked.
    expect(find.byType(BottomSheet, skipOffstage: false), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  testWidgets('the coach card asks for the coach password', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    await tester.tap(find.text("I'm the coach"));
    await tester.pumpAndSettle();
    expect(find.text('Enter the coach password'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'wrong');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('That is not the coach password.'), findsOneWidget);
  });
}
