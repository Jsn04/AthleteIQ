import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/features/auth/presentation/widgets/landing_parts.dart';

/// Renders the three portal stat tiles at a given width and text scale.
Widget host(double width, double scale) => MediaQuery(
  data: MediaQueryData(
    size: Size(width, 740),
    textScaler: TextScaler.linear(scale),
  ),
  child: MaterialApp(
    theme: AppTheme.dark(),
    home: const Scaffold(
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: PortalStats(),
      ),
    ),
  ),
);

void main() {
  testWidgets('shows the website\'s three numbers', (tester) async {
    await tester.pumpWidget(host(390, 1));
    // The numbers count up on first appearance; settle before reading them.
    await tester.pumpAndSettle();
    expect(find.text('3 min'), findsOneWidget);
    expect(find.text('15+'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(find.text('Squad logged'), findsOneWidget);
    expect(find.text('Readiness scale'), findsOneWidget);
  });

  // Section 7 of the brief: a small phone and 1.3x text, no overflow.
  for (final (width, scale) in const [
    (360.0, 1.0),
    (360.0, 1.3),
    (320.0, 1.3),
  ]) {
    testWidgets('does not overflow at ${width}px, ${scale}x text', (
      tester,
    ) async {
      await tester.pumpWidget(host(width, scale));
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'overflowed at ${width}px / ${scale}x',
      );
    });
  }
}
