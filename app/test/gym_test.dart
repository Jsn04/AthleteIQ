import 'package:flutter_test/flutter_test.dart';

import 'package:athleteiq/core/utils/format.dart';
import 'package:athleteiq/features/gym/data/gym_session.dart';

void main() {
  group('GymSession.parse', () {
    test('reads a trainer row the way the website writes it', () {
      final s = GymSession.parse({
        'athlete_name': ' Ravi Kumar ',
        'logged_by': 'trainer',
        'muscle_groups': ['Chest', 'Back'],
        'workout_type': 'Strength, HIIT',
        'session_duration': 45,
        'intensity': 'Intense',
        'progression': 'Heavier',
        'goal_progress': 'On Track',
        'notes': 'Up 5kg on bench',
        'created_at': '2026-12-20T08:00:00Z',
      });

      expect(s, isNotNull);
      expect(s!.memberName, 'Ravi Kumar');
      expect(s.muscleGroups, ['Chest', 'Back']);
      expect(s.muscleLabel, 'Chest, Back');
      expect(s.workoutType, 'Strength, HIIT');
      expect(s.durationMinutes, 45);
      expect(s.notes, 'Up 5kg on bench');
    });

    test("skips a member's own check-in", () {
      // logged_by is the only thing separating the two in `checkins`, so
      // getting this wrong puts wellness rows in the training log.
      final s = GymSession.parse({
        'athlete_name': 'Ravi',
        'energy': 7,
        'sleep': 8,
        'created_at': '2026-12-20T08:00:00Z',
      });
      expect(s, isNull);
    });

    test('skips a row with no name', () {
      expect(
        GymSession.parse({'logged_by': 'trainer', 'athlete_name': '  '}),
        isNull,
      );
    });

    test('survives a row with the gym columns missing', () {
      // What a row looks like if only part of the migration ran.
      final s = GymSession.parse({
        'athlete_name': 'Ravi',
        'logged_by': 'trainer',
        'created_at': '2026-12-20T08:00:00Z',
      });
      expect(s, isNotNull);
      expect(s!.muscleGroups, isEmpty);
      expect(s.durationMinutes, isNull);
      expect(s.muscleLabel, '');
    });

    test('isToday compares calendar days, not elapsed hours', () {
      final now = DateTime.now();
      final lateLastNight = DateTime(now.year, now.month, now.day, 0, 30);
      final s = GymSession.parse({
        'athlete_name': 'Ravi',
        'logged_by': 'trainer',
        'created_at': lateLastNight.toUtc().toIso8601String(),
      });
      expect(s!.isToday, isTrue);
    });
  });

  group('the option sets match the website', () {
    test('muscles, workouts, durations', () {
      expect(GymOptions.muscles, [
        'Chest',
        'Back',
        'Legs',
        'Shoulders',
        'Arms',
        'Core',
        'Full Body',
      ]);
      expect(GymOptions.workouts, [
        'Strength',
        'Cardio',
        'HIIT',
        'Flexibility',
        'Mobility',
      ]);
      expect(GymOptions.durations, [30, 45, 60, 90]);
    });

    test('intensity, progression and goal wording', () {
      // These strings are stored, not just displayed: the website groups
      // and colours on them, so a reworded option splits the data.
      expect(GymOptions.intensities, ['Light', 'Moderate', 'Intense']);
      expect(GymOptions.progressions, ['Lighter', 'Same', 'Heavier']);
      expect(GymOptions.goals, ['On Track', 'Progressing', 'Needs Attention']);
    });
  });

  group('relativeDay', () {
    final now = DateTime.now();

    test('today and yesterday', () {
      expect(relativeDay(now), 'Today');
      expect(
        relativeDay(DateTime(now.year, now.month, now.day - 1, 23)),
        'Yesterday',
      );
    });

    test('a few days back', () {
      expect(
        relativeDay(DateTime(now.year, now.month, now.day - 3)),
        '3 days ago',
      );
    });

    test('past a week it gives a date', () {
      expect(relativeDay(DateTime(2026, 3, 9)), contains('Mar'));
    });

    test('null is empty, not a crash', () {
      expect(relativeDay(null), '');
    });
  });
}
