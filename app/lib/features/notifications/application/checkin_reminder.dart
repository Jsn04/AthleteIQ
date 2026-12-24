import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/network/api_client.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/training_window.dart';
import 'push_service.dart';

/// When an athlete wants to be reminded to check in.
class ReminderChoice {
  const ReminderChoice({this.on = true, this.at});

  final bool on;

  /// A time they picked. Null means before training.
  final TimeOfDay? at;
}

/// Two hours before training. Android may hold a reminder back by up to an hour
/// to save battery, and the coach should have the answers before it starts.
/// Five o'clock when nobody has said when the academy trains.
TimeOfDay beforeTraining(TrainingWindow? training) {
  final start = training?.start;
  if (start == null) return const TimeOfDay(hour: 17, minute: 0);
  final minutes = (start.hour * 60 + start.minute - 120) % (24 * 60);
  // Nobody wants a phone going off at four in the morning.
  final fair = minutes < 6 * 60 && start.hour >= 5 ? 6 * 60 : minutes;
  return TimeOfDay(hour: fair ~/ 60, minute: fair % 60);
}

/// The next reminders, one a day. Today is left out once it has been answered
/// or the time has gone. They stop after two weeks without opening the app:
/// somebody who has left shouldn't be reminded for ever.
List<DateTime> reminderDays(
  DateTime now,
  TimeOfDay at, {
  required bool doneToday,
  int days = 14,
}) {
  final today = DateTime(now.year, now.month, now.day, at.hour, at.minute);
  return [
    for (var i = 0; i < days; i++)
      if (i > 0 || (!doneToday && today.isAfter(now)))
        DateTime(now.year, now.month, now.day + i, at.hour, at.minute),
  ];
}

class ReminderSettings extends AsyncNotifier<ReminderChoice> {
  static const _on = 'checkin_reminder_on', _at = 'checkin_reminder_at';

  @override
  Future<ReminderChoice> build() async {
    final p = await SharedPreferences.getInstance();
    final at = p.getInt(_at);
    return ReminderChoice(
      on: p.getBool(_on) ?? true,
      at: at == null ? null : TimeOfDay(hour: at ~/ 60 % 24, minute: at % 60),
    );
  }

  Future<void> choose(ReminderChoice c) async {
    state = AsyncData(c);
    final p = await SharedPreferences.getInstance();
    await p.setBool(_on, c.on);
    final at = c.at;
    at == null
        ? await p.remove(_at)
        : await p.setInt(_at, at.hour * 60 + at.minute);
  }
}

final reminderSettingsProvider =
    AsyncNotifierProvider<ReminderSettings, ReminderChoice>(
      ReminderSettings.new,
    );

/// When the academy trains now. The coach may have changed it since this
/// phone signed in; without a connection the last known time is used.
final trainingTimeProvider = FutureProvider<TrainingWindow?>((ref) async {
  final (id, last) = ref.watch(
    sessionProvider.select((s) => (s?.academyId, s?.sessionTime)),
  );
  if (id == null) return null;
  try {
    final r = await ref
        .read(apiProvider)
        .get('/wellness/session-time', query: {'academy_id': id});
    return TrainingWindow.parse((r as Map)['session_time']) ??
        TrainingWindow.parse(last);
  } catch (_) {
    return TrainingWindow.parse(last);
  }
});

/// The time a reminder will come, or null when they are off.
final reminderTimeProvider = Provider<TimeOfDay?>((ref) {
  final choice = ref.watch(reminderSettingsProvider).value;
  if (choice == null || !choice.on) return null;
  return choice.at ?? beforeTraining(ref.watch(trainingTimeProvider).value);
});

/// Keeps the phone's reminders in step with all of the above. They are set on
/// the phone itself, so they come even when the server is asleep.
final checkinReminderProvider = FutureProvider<void>((ref) async {
  // Until the saved session has been read, nobody looks signed in, and that
  // must not clear what is set.
  if (!ref.watch(bootProvider).hasValue) return;
  final push = ref.read(pushServiceProvider);
  final name = ref.watch(
    sessionProvider.select(
      (s) => s != null && s.isAthlete ? s.athleteName : '',
    ),
  );
  final allowed = ref.watch(pushStatusProvider.select((s) => s.allowed));
  if (name.isEmpty) return push.remind(const []);
  if (allowed != true) return;
  final settings = ref.watch(reminderSettingsProvider);
  final training = ref.watch(trainingTimeProvider);
  final history = ref.watch(historyProvider(name));
  if (settings.isLoading || training.isLoading) return;
  final at = ref.watch(reminderTimeProvider);
  if (at == null) return push.remind(const []);
  // Whether today is answered isn't known yet, so what is set stays set.
  if (!history.hasValue) return;
  await push.remind(
    reminderDays(
      DateTime.now(),
      at,
      doneToday: CheckinHistory.of(history.value!).today != null,
    ),
  );
});
