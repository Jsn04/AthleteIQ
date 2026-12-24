import 'package:flutter_test/flutter_test.dart';

import 'package:athleteiq/features/auth/data/session.dart';
import 'package:athleteiq/features/notifications/application/push_service.dart';

void main() {
  const coach = Session(
    academyId: 'a',
    academyName: 'A',
    role: Session.roleCoach,
  );
  const athlete = Session(
    academyId: 'a',
    academyName: 'A',
    role: Session.roleAthlete,
  );

  test('notification taps go to the appropriate page for the saved role', () {
    final risk = PushTarget.from({
      'type': 'risk',
      'athlete_name': 'Riya Shah',
    })!;
    final message = PushTarget.from({
      'type': 'message',
      'athlete_name': 'Riya Shah',
    })!;
    final reminder = PushTarget.from({})!;
    expect(locationForPush(risk, coach), '/athlete/Riya%20Shah');
    expect(locationForPush(message, coach), '/messages/Riya%20Shah');
    expect(locationForPush(reminder, athlete), '/check-in');
    expect(locationForPush(reminder, coach), isNull);
    expect(locationForPush(risk, athlete), isNull);
    // An athlete's own conversation opens over their home.
    expect(locationForPush(message, athlete), '/home');
    expect(locationForPush(message, null), isNull);
    expect(PushTarget.from({'type': 'risk'}), isNull);
  });
}
