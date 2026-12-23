import 'package:flutter_test/flutter_test.dart';

import 'package:athleteiq/core/utils/format.dart';
import 'package:athleteiq/features/gym/data/gym_options.dart';

void main() {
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
