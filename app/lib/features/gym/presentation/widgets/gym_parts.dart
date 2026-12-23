import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/ui/kit.dart';
import '../../../squad/presentation/widgets/athlete_parts.dart';

/// What every gym page says about one logged session.

List<String> parts(Json log) {
  final g = log['muscle_groups'];
  return g is List ? [for (final m in g) '$m'] : const [];
}

Color goalColour(Object? goal) => switch (goal) {
  'On Track' => Tw.emerald400,
  'Progressing' => Tw.blue400,
  'Needs Attention' => Tw.amber400,
  _ => Tw.gray500,
};

Color intensityColour(Object? i) => switch (i) {
  'Intense' => Tw.rose400,
  'Moderate' => Tw.amber400,
  _ => Tw.emerald400,
};

/// Minutes logged by the trainer in the last seven days.
int weekMinutes(List<Json> logs) {
  final from = DateTime.now().subtract(const Duration(days: 7));
  var sum = 0;
  for (final l in logs) {
    if (rowTime(l)?.isAfter(from) ?? false) {
      sum += (num.tryParse('${l['session_duration']}') ?? 0).round();
    }
  }
  return sum;
}

StatCard weekCard(List<Json> logs, String who) {
  final minutes = weekMinutes(logs);
  return StatCard(
    label: 'This week',
    value: minutes == 0 ? '–' : '$minutes',
    colour: Tw.blue400,
    sub: 'Minutes, ${logs.length} session${logs.length == 1 ? '' : 's'} logged',
    info: 'Total minutes logged for $who in the last 7 days.',
  );
}

class BodyParts extends StatelessWidget {
  const BodyParts(this.log, {super.key});

  final Json log;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [for (final p in parts(log)) SmallTag(p, Tw.blue400)],
  );
}

/// The last session a trainer wrote down.
class LastSession extends StatelessWidget {
  const LastSession(this.log, {super.key});

  final Json log;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label(
          'Last session',
          size: 12,
          icon: Icons.fitness_center_rounded,
        ),
        const SizedBox(height: 12),
        SessionLine(log),
      ],
    ),
  );
}

/// The sessions before it.
class SessionHistory extends StatelessWidget {
  const SessionHistory(this.logs, {super.key, this.most = 8});

  final List<Json> logs;
  final int most;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
    child: Column(
      children: [
        for (final (i, l) in logs.take(most).indexed) ...[
          if (i > 0) Divider(height: 1, color: Tw.gray700),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: SessionLine(l),
          ),
        ],
      ],
    ),
  );
}

/// One session: what, when, how long, how hard, and what for.
class SessionLine extends StatelessWidget {
  const SessionLine(this.log, {super.key});

  final Json log;

  @override
  Widget build(BuildContext context) {
    final notes = Fmt.prose(log['notes']);
    final goal = log['goal_progress'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                '${log['workout_type'] ?? 'Workout'}',
                style: tx(16, Tw.ink, weight: semibold, height: 1.35),
              ),
            ),
            const SizedBox(width: 10),
            Text(Fmt.ago(rowTime(log)), style: tx(13, Tw.gray500)),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (log['session_duration'] != null)
              Tag(
                '${log['session_duration']} min',
                colour: Tw.gray300,
                fill: Tw.gray850,
                icon: Icons.schedule_rounded,
              ),
            if (log['intensity'] != null)
              Tag(
                '${log['intensity']}',
                colour: intensityColour(log['intensity']),
              ),
            if (log['progression'] != null)
              Tag('${log['progression']}', colour: Tw.purple400),
            if (goal != null) Tag('$goal', colour: goalColour(goal)),
            for (final p in parts(log)) Tag(p, colour: Tw.blue400),
          ],
        ),
        if (notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(notes, style: tx(14, Tw.gray400, height: 1.5)),
          ),
      ],
    );
  }
}
