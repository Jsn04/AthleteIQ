/// One session a trainer logged for a member.
///
/// These live in `checkins` alongside member self check-ins, told apart by
/// `logged_by`: null is the member's own wellness check-in, 'trainer' is a
/// session the trainer recorded. That is the website's shape, and matching
/// it exactly is the point -- the app used to write a different set of
/// fields to a different table, so a session logged on a phone never
/// reached the gym dashboard on the web.
class GymSession {
  const GymSession({
    required this.memberName,
    this.muscleGroups = const [],
    this.workoutType = '',
    this.durationMinutes,
    this.intensity = '',
    this.progression = '',
    this.goalProgress = '',
    this.notes = '',
    this.loggedAt,
  });

  static GymSession? parse(Object? raw) {
    if (raw is! Map) return null;
    String at(String k) => (raw[k] ?? '').toString().trim();

    final name = at('athlete_name');
    if (name.isEmpty) return null;
    // Only trainer-logged rows; a member's own check-in has no logged_by.
    if (at('logged_by') != 'trainer') return null;

    final groups = raw['muscle_groups'];
    return GymSession(
      memberName: name,
      muscleGroups: groups is List
          ? groups
                .map((g) => g.toString().trim())
                .where((g) => g.isNotEmpty)
                .toList()
          : const [],
      workoutType: at('workout_type'),
      durationMinutes: int.tryParse(at('session_duration')),
      intensity: at('intensity'),
      progression: at('progression'),
      goalProgress: at('goal_progress'),
      notes: at('notes'),
      loggedAt: DateTime.tryParse(at('created_at'))?.toLocal(),
    );
  }

  final String memberName;
  final List<String> muscleGroups;
  final String workoutType;
  final int? durationMinutes;
  final String intensity;
  final String progression;
  final String goalProgress;
  final String notes;
  final DateTime? loggedAt;

  bool get isToday {
    final at = loggedAt;
    if (at == null) return false;
    final now = DateTime.now();
    return at.year == now.year && at.month == now.month && at.day == now.day;
  }

  /// "Chest, Back" -- what the row leads with, since it is the thing a
  /// trainer scans for when deciding what to work next.
  String get muscleLabel => muscleGroups.join(', ');
}

/// The fixed option sets, copied from the website's gym log so the two
/// clients write the same vocabulary. Anything else and the dashboard's
/// grouping silently splits.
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
