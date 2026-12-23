/// One suggested drill from /ai/drills/{name}.
///
/// The endpoint returns a list of maps. They used to be pushed through
/// toString(), which printed `{name: Edge Precision Circuit, category:
/// Skill, ...}` on the athlete's page where a coach expected a drill.
class Drill {
  const Drill({
    required this.name,
    this.category = '',
    this.duration = '',
    this.intensity = '',
    this.reason = '',
  });

  /// Accepts either a map or a bare string.
  ///
  /// The string form is what an older backend sent, and what this app will
  /// get from any academy whose server has not been redeployed. Dropping
  /// it would empty the section rather than degrade it.
  static Drill? parse(Object? raw) {
    if (raw is String) {
      final line = raw.trim();
      return line.isEmpty ? null : Drill(name: line);
    }
    if (raw is Map) {
      String at(String k) => (raw[k] ?? '').toString().trim();
      final name = at('name');
      if (name.isEmpty) return null;
      return Drill(
        name: name,
        category: at('category'),
        duration: at('duration'),
        intensity: at('intensity'),
        reason: at('reason'),
      );
    }
    return null;
  }

  final String name;

  /// Skill, Strength, Recovery … whatever the model picked.
  final String category;

  /// Free text from the model, such as "20 min". Not a number: it writes
  /// "15-20 min" often enough that parsing it would lose information.
  final String duration;
  final String intensity;

  /// Why this drill, for this athlete, today.
  final String reason;
}
