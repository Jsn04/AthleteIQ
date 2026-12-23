import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/kit.dart';
import '../../../../core/ui/stage.dart';
import '../../../../core/widgets/motion.dart' show PressScale;
import '../../../athlete/application/athlete_providers.dart';
import '../../application/squad_providers.dart';
import 'people_sheet.dart';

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
    final high = <Json>[], caution = <Json>[], low = <Json>[];
    final absent = <Json>[];
    final waiting = <Json>[];
    for (final a in squad) {
      if (!gym) {
        // The same verdict as the list below and every badge.
        switch (ref.watch(verdictProvider('${a['name']}'))) {
          case 'red':
            high.add(a);
          case 'yellow':
            caution.add(a);
          case 'green':
            low.add(a);
        }
      }
      if (!checkins.containsKey(norm(a['name']))) waiting.add(a);
      if (marks[norm(a['name'])] == 'absent') absent.add(a);
    }
    final active = squad.length - waiting.length;
    final flagged = high.length + caution.length;
    final share = squad.isEmpty ? 0 : (active / squad.length * 100).round();
    final light = high.isNotEmpty ? Stage.risk('red') : const Color(0xFF818CF8);
    return Stage(
      light: light,
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Row(
            children: [
              PressScale(
                onTap: waiting.isEmpty
                    ? null
                    : () => showPeople(context, 'Not checked in yet', waiting),
                child: Dial(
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
                          : flagged == 0
                          ? 'No one is flagged right now.'
                          : '$flagged to look at before you train.',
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
                _count(context, squad.length, 'Members', Colors.white),
                const SizedBox(width: 8),
                _count(context, sessions, 'Sessions', const Color(0xFFC084FC)),
              ] else ...[
                _count(
                  context,
                  high.length,
                  'High risk',
                  Stage.risk('red'),
                  high,
                ),
                const SizedBox(width: 8),
                _count(
                  context,
                  caution.length,
                  'Caution',
                  Stage.risk('yellow'),
                  caution,
                ),
              ],
              const SizedBox(width: 8),
              if (gym)
                _count(context, absent.length, 'Absent', Stage.muted, absent)
              else
                _count(
                  context,
                  low.length,
                  'Low risk',
                  Stage.risk('green'),
                  low,
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// A number, and the people behind it when it is tapped.
  Widget _count(
    BuildContext context,
    int value,
    String label,
    Color colour, [
    List<Json> people = const [],
  ]) => Expanded(
    child: Semantics(
      button: people.isNotEmpty,
      label: '$value $label',
      excludeSemantics: true,
      onTap: people.isEmpty ? null : () => showPeople(context, label, people),
      child: PressScale(
        onTap: people.isEmpty ? null : () => showPeople(context, label, people),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: people.isEmpty ? 0 : .07),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Figure(
                value,
                style: score(32, value == 0 ? Stage.faint : colour),
              ),
              const SizedBox(height: 3),
              Text(label, style: tx(12.5, Stage.muted, height: 1.3)),
            ],
          ),
        ),
      ),
    ),
  );
}
