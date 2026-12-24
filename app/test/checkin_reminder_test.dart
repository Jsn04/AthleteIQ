import 'package:athleteiq/features/auth/data/training_window.dart';
import 'package:athleteiq/features/notifications/application/checkin_reminder.dart';
import 'package:athleteiq/features/notifications/application/push_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const five = TimeOfDay(hour: 17, minute: 0);

  test('it comes two hours before training', () {
    TimeOfDay at(String? t) => beforeTraining(TrainingWindow.parse(t));
    expect(at('18:30-20:00'), const TimeOfDay(hour: 16, minute: 30));
    expect(at(null), five);
    // Early training doesn't mean a phone going off at four.
    expect(at('05:30-07:00'), const TimeOfDay(hour: 6, minute: 0));
    expect(at('00:30-02:00'), const TimeOfDay(hour: 22, minute: 30));
  });

  test('one a day, leaving out today once it is answered or gone', () {
    final noon = DateTime(2026, 12, 24, 12);
    final open = reminderDays(noon, five, doneToday: false);
    expect(open.first, DateTime(2026, 12, 24, 17));
    expect(open, hasLength(14));
    final done = reminderDays(noon, five, doneToday: true);
    expect(done.first, DateTime(2026, 12, 25, 17));
    expect(done, hasLength(13));
    final evening = DateTime(2026, 12, 24, 17);
    expect(
      reminderDays(evening, five, doneToday: false).first,
      DateTime(2026, 12, 25, 17),
    );
    // Over the end of the year, and never twice on a day.
    expect(open.last, DateTime(2027, 1, 6, 17));
    expect({for (final t in open) PushService.reminderId(t)}, hasLength(14));
  });

  test('a day keeps its id whatever the time', () {
    expect(
      PushService.reminderId(DateTime(2026, 12, 24, 0, 5)),
      PushService.reminderId(DateTime(2026, 12, 24, 23, 55)),
    );
  });
}
