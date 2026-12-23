import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/web/web_kit.dart';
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
    label: 'This Week',
    value: minutes == 0 ? '—' : '$minutes min',
    colour: Tw.blue400,
    sub: '${logs.length} session${logs.length == 1 ? '' : 's'} logged',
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
