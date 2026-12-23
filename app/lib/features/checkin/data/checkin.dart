/// One day's wellness answers.
///
/// The four scales and their 1–10 range match the web form and the columns
/// the readiness model reads. Changing either here breaks the baseline
/// silently, which is the worst kind of break: the numbers keep arriving and
/// stop meaning anything.
class Checkin {
  const Checkin({
    required this.athleteName,
    required this.energy,
    required this.sleep,
    required this.soreness,
    required this.mood,
    this.notes = '',
    this.takenAt,
  });

  final String athleteName;
  final int energy;
  final int sleep;
  final int soreness;
  final int mood;
  final String notes;

  /// When the athlete actually answered, which is not when it reaches the
  /// server if the phone was offline at the time.
  final DateTime? takenAt;

  Map<String, dynamic> toJson() => {
    'athlete_name': athleteName,
    'energy': energy,
    'sleep': sleep,
    'soreness': soreness,
    'mood': mood,
    'notes': notes,
    if (takenAt != null) 'created_at': takenAt!.toUtc().toIso8601String(),
  };
}
