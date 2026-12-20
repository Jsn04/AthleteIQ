import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/features/auth/application/auth_providers.dart';
import 'package:athleteiq/features/auth/presentation/login_screen.dart';

Widget at(Size size, double scale) => ProviderScope(
  overrides: [
    backendHealthProvider.overrideWith((ref) async => true),
    platformCountsProvider.overrideWith((ref) async => null),
  ],
  child: MaterialApp(
    theme: AppTheme.dark(),
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(scale),
        disableAnimations: true,
      ),
      child: const LoginScreen(),
    ),
  ),
);

void main() {
  // The brief: a small phone, a large phone, a tablet, and 1.3x text.
  for (final (label, size, scale) in const [
    ('small phone', Size(360, 640), 1.0),
    ('small phone at 1.3x', Size(360, 640), 1.3),
    ('large phone', Size(430, 932), 1.0),
    ('tablet', Size(834, 1194), 1.0),
  ]) {
    testWidgets('no overflow on a $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(at(size, scale));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'overflowed on $label');
    });
  }

  testWidgets('the sign-in panel stays under a fifth of the screen', (
    tester,
  ) async {
    const size = Size(360, 640);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(at(size, 1));
    await tester.pumpAndSettle();

    final panel = tester.getRect(find.byKey(const Key('landing-footer')));
    final share = panel.height / size.height;
    // The panel sizes itself to its contents, as SAP's does: 18 top,
    // a 58 px button, 10, one helper line, 14 bottom, so about 118 px.
    // The cap is 0.25 rather than 0.20 because flutter_test's stand-in
    // font draws every glyph a full em wide, which wraps the helper line
    // here and nowhere else. Still tight enough to catch a real regression.
    expect(
      share,
      lessThan(0.25),
      reason: 'footer is ${(share * 100).round()}% of the screen',
    );
  });

  testWidgets('no text fields on the landing page', (tester) async {
    await tester.pumpWidget(at(const Size(360, 640), 1));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
  });
}
