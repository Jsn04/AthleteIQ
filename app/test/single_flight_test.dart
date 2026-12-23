import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:athleteiq/core/utils/single_flight.dart';

void main() {
  test('a second call while the first is running is ignored', () async {
    final gate = SingleFlight();
    final release = Completer<void>();
    var opened = 0;

    final first = gate.run(() async {
      opened++;
      await release.future;
    });
    final second = await gate.run(() async => opened++);

    expect(second, isFalse);
    expect(opened, 1);
    release.complete();
    expect(await first, isTrue);
  });

  test('it can run again once the first has finished', () async {
    final gate = SingleFlight();
    var opened = 0;
    await gate.run(() async => opened++);
    await gate.run(() async => opened++);
    expect(opened, 2);
  });

  test('it lets go even if the action throws', () async {
    final gate = SingleFlight();
    await expectLater(
      gate.run(() async => throw StateError('boom')),
      throwsStateError,
    );
    expect(gate.running, isFalse);
    expect(await gate.run(() async {}), isTrue);
  });
}
