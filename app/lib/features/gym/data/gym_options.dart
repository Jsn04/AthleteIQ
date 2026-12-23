/// The fixed choices for a gym session, the same on the website, so both
/// write one vocabulary.
abstract final class GymOptions {
  static const muscles = [
    'Chest',
    'Back',
    'Legs',
    'Shoulders',
    'Arms',
    'Core',
    'Full Body',
  ];
  static const workouts = [
    'Strength',
    'Cardio',
    'HIIT',
    'Flexibility',
    'Mobility',
  ];
  static const durations = [30, 45, 60, 90];
  static const intensities = ['Light', 'Moderate', 'Intense'];
  static const progressions = ['Lighter', 'Same', 'Heavier'];
  static const goals = ['On Track', 'Progressing', 'Needs Attention'];
}
