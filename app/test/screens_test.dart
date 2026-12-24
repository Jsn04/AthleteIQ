import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:athleteiq/core/router/app_routes.dart';

import 'support/app.dart';
import 'support/fake_api.dart';

/// Every page, for whoever can open it.
final _pages = <({String who, bool gym, String at})>[
  (who: '', gym: false, at: AppRoutes.landing),
  (who: 'none', gym: false, at: AppRoutes.role),
  (who: 'none', gym: false, at: AppRoutes.join),
  for (final at in [
    AppRoutes.home,
    AppRoutes.checkIn,
    AppRoutes.editProfile,
    AppRoutes.meditation,
    AppRoutes.vitals,
  ])
    (who: 'athlete', gym: false, at: at),
  (who: 'parent', gym: false, at: AppRoutes.home),
  for (final at in [
    AppRoutes.home,
    AppRoutes.athletes,
    AppRoutes.planner,
    AppRoutes.messages,
    AppRoutes.academy,
    AppRoutes.athlete(FakeApi.names[2]),
    AppRoutes.sport('Skating'),
  ])
    (who: 'coach', gym: false, at: at),
  (who: 'coach', gym: true, at: AppRoutes.home),
  (who: 'coach', gym: true, at: AppRoutes.trainingLog),
  (who: 'coach', gym: false, at: AppRoutes.performance),
  (who: 'coach', gym: true, at: AppRoutes.athlete(FakeApi.names[2])),
  (who: 'athlete', gym: true, at: AppRoutes.home),
];

void main() {
  setUpAll(loadFonts);

  Future<void> visit(
    WidgetTester tester,
    ({String who, bool gym, String at}) p, {
    ThemeMode look = ThemeMode.dark,
    Size size = const Size(360, 740),
    double text = 1,
    FakeApi? api,
    bool still = false,
    String? save,
  }) async {
    final router = await openApp(
      tester,
      api: api ?? FakeApi(gym: p.gym),
      stored: p.who.isEmpty ? {} : signedIn(p.who, gym: p.gym),
      look: look,
      size: size,
      text: text,
      still: still,
    );
    if (router.state.uri.toString() != p.at) {
      router.push(p.at);
      await play(tester);
    }
    expect(router.state.uri.toString(), p.at, reason: 'sent somewhere else');
    expect(tester.takeException(), isNull);
    if (save != null) await shot(tester, save);

    // Down the page, where anything lazy is built as it comes into view.
    for (var i = 0; i < 5; i++) {
      await tester.dragFrom(
        Offset(size.width / 2, size.height * .7),
        Offset(0, -size.height * .5),
      );
      await play(tester, 6);
      expect(tester.takeException(), isNull);
    }
    if (save != null) await shot(tester, '$save-end');
    await closeApp(tester);
    expect(tester.takeException(), isNull);
  }

  String name(({String who, bool gym, String at}) p) =>
      '${p.who.isEmpty ? 'nobody' : p.who}${p.gym ? ' gym' : ''} ${p.at}';
  String file(({String who, bool gym, String at}) p) =>
      name(p).replaceAll(RegExp('[^a-zA-Z]+'), '_');

  for (final p in _pages) {
    testWidgets('dark: ${name(p)}', (t) => visit(t, p, save: file(p)));
    testWidgets(
      'light: ${name(p)}',
      (t) => visit(t, p, look: ThemeMode.light, save: '${file(p)}_light'),
    );
    testWidgets(
      'small phone, large text: ${name(p)}',
      (t) => visit(
        t,
        p,
        size: const Size(320, 600),
        text: 1.4,
        save: '${file(p)}_small',
      ),
    );
    testWidgets(
      'nothing logged yet: ${name(p)}',
      (t) => visit(
        t,
        p,
        api: FakeApi(gym: p.gym, blank: true),
        save: '${file(p)}_empty',
      ),
    );
    testWidgets(
      'server down, motion off: ${name(p)}',
      (t) => visit(t, p, api: FakeApi(gym: p.gym, fail: true), still: true),
    );
  }
}
