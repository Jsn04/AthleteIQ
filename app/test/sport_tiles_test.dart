import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/theme/app_theme.dart';
import 'package:athleteiq/features/auth/presentation/widgets/landing_parts.dart';

Widget host(Size size) => MaterialApp(
  theme: AppTheme.dark(),
  home: MediaQuery(
    data: MediaQueryData(size: size, disableAnimations: true),
    child: const Scaffold(body: Center(child: SportsCarousel())),
  ),
);

void main() {
  // The bug this guards: the carousel used to sit in an Expanded, so on a
  // tall phone each tile stretched into a 130 x 550 capsule. The strip is
  // now sized from the width, so the tiles stay near-square at any height.
  for (final size in const [
    Size(400, 1000),
    Size(360, 640),
    Size(360, 740),
    Size(430, 1400),
  ]) {
    testWidgets('the centre tile stays near-square at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(host(size));
      await tester.pumpAndSettle();

      final tiles = find.byType(AspectRatio);
      expect(tiles, findsWidgets, reason: 'no tiles built at $size');

      // Check every tile on screen, not only the centre one: the side
      // tiles are what stretched most visibly before.
      for (final tile in tiles.evaluate()) {
        final box = tile.renderObject! as RenderBox;
        expect(
          box.size.height,
          lessThanOrEqualTo(box.size.width * 1.1),
          reason: 'tile is ${box.size} at $size',
        );
      }
    });
  }

  testWidgets('the strip is sized from the width, not the page', (
    tester,
  ) async {
    const size = Size(400, 1000);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(size));
    await tester.pumpAndSettle();

    // pageW * 1.08 + 28, as on SAP, plus the dots and their gaps.
    final carousel = tester.getSize(find.byType(SportsCarousel));
    expect(carousel.height, closeTo(400 * 0.32 * 1.08 + 28 + 29, 2));
  });
}
