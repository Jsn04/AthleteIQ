import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/kit.dart';
import '../../../../core/ui/stage.dart';
import '../../../../core/utils/json.dart';
import '../../application/squad_providers.dart';

/// The whole squad in one look: who has checked in, and the counts that
/// need a coach.
class SquadToday extends ConsumerWidget {
  const SquadToday({super.key, this.gym = false, this.sessions = 0});

  final bool gym;

  /// How many sessions a trainer has logged today.
  final int sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final squad = ref.watch(squadProvider);
    final checkins = ref.watch(checkinsProvider);
    final marks = ref.watch(attendanceProvider).value ?? const {};
    var high = 0, caution = 0, active = 0, absent = 0;
    for (final a in squad) {
      if (!gym) {
        switch (ref.watch(verdictProvider('${a['name']}'))) {
          case 'red':
            high++;
          case 'yellow':
            caution++;
        }
      }
      if (checkins.containsKey(norm(a['name']))) active++;
      if (marks[norm(a['name'])] == 'absent') absent++;
    }
    final share = squad.isEmpty ? 0 : (active / squad.length * 100).round();
    final light = high > 0 ? Stage.risk('red') : const Color(0xFF818CF8);
    return Stage(
      light: light,
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Row(
            children: [
              Dial(
                value: share,
                colour: const Color(0xFF818CF8),
                size: 128,
                stroke: 11,
                track: Stage.track,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Figure(active, style: score(52, Colors.white)),
                    Text(
                      'of ${squad.length}',
                      style: tx(13, Stage.muted, height: 1.2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active == 0
                          ? 'Nobody has checked in yet'
                          : active == squad.length
                          ? 'Everyone has checked in'
                          : 'Checked in today',
                      style: tx(
                        20,
                        Colors.white,
                        weight: bold,
                        tracking: tight,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      gym
                          ? '$sessions session${sessions == 1 ? '' : 's'} logged today'
                          : high + caution == 0
                          ? 'No one is flagged right now.'
                          : '${high + caution} to look at before you train.',
                      style: tx(14, Stage.muted, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              if (gym) ...[
                _count(squad.length, 'Members', Colors.white),
                _count(sessions, 'Sessions', const Color(0xFFC084FC)),
              ] else ...[
                _count(high, 'High risk', Stage.risk('red')),
                _count(caution, 'Caution', Stage.risk('yellow')),
              ],
              _count(absent, 'Absent', Stage.muted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _count(int value, String label, Color colour) => Expanded(
    child: Column(
      children: [
        Figure(value, style: score(32, value == 0 ? Stage.faint : colour)),
        const SizedBox(height: 3),
        Text(label, style: tx(12.5, Stage.muted, height: 1.3)),
      ],
    ),
  );
}
