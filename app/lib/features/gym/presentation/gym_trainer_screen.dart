import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../profile/presentation/widgets/change_password.dart';
import '../../../core/constants/metrics.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/nav.dart';
import '../../../core/ui/polling.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../auth/application/auth_providers.dart';
import '../../performance/presentation/team_performance_card.dart';
import '../../squad/application/squad_providers.dart';
import '../../squad/presentation/widgets/add_athlete.dart';
import '../../squad/presentation/widgets/athlete_card.dart';
import '../../squad/presentation/widgets/athlete_parts.dart';
import '../../squad/presentation/widgets/squad_today.dart';
import 'widgets/gym_log_modal.dart';
import 'widgets/gym_parts.dart';

/// A trainer's first tab: who is in today, and every member.
class GymTrainerScreen extends ConsumerStatefulWidget {
  const GymTrainerScreen({super.key});

  @override
  ConsumerState<GymTrainerScreen> createState() => _GymTrainerScreenState();
}

class _GymTrainerScreenState extends ConsumerState<GymTrainerScreen>
    with Polling {
  @override
  void poll() => refreshSquad(ref);

  Future<void> _refresh() async {
    poll();
    await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final roster = ref.watch(rosterProvider);
    final members = roster.value ?? const <Json>[];
    final checkins = ref.watch(checkinsProvider);
    final last = <String, Json>{};
    var today = 0;
    final now = DateTime.now();
    for (final l in ref.watch(gymSessionsProvider).value ?? const <Json>[]) {
      last.putIfAbsent(norm(l['athlete_name']), () => l);
      if (DateUtils.isSameDay(rowTime(l), now)) today++;
    }
    return AppPage(
      title: me.academyName.isEmpty ? 'Your gym' : me.academyName,
      sub: DateFormat('EEEE d MMMM').format(now),
      lazy: true,
      onRefresh: _refresh,
      children: [
        if (!roster.hasValue)
          roster.hasError ? LoadFailed(onRetry: _refresh) : const PageSkeleton()
        else if (members.isEmpty)
          Empty(
            icon: Icons.groups_rounded,
            title: 'No members yet',
            text: 'Add a member yourself, or let them make their own profile from the sign-in page on this phone.',
            action: 'Add a member',
            onTap: () => showAddAthlete(context, ref),
          )
        else ...[
          const FirstPasswordCard(key: ValueKey('password')),
          SquadToday(key: const ValueKey('today'), gym: true, sessions: today),
          const Gap(12),
          const TeamPerformanceCard(key: ValueKey('performance')),
          const Gap(26),
          const SectionLabel('Members', key: ValueKey('members')),
          const Gap(12),
          for (final m in members) ...[
            _Member(
              m,
              key: ValueKey(m['id']),
              checkin: checkins[norm(m['name'])],
              log: last[norm(m['name'])],
              onLog: () {
                if (requireAccess(ref)) showGymLog(context, '${m['name']}');
              },
            ),
            const Gap(12),
          ],
        ],
      ],
    );
  }
}

class _Member extends StatelessWidget {
  const _Member(
    this.member, {
    super.key,
    required this.checkin,
    required this.log,
    required this.onLog,
  });

  final Json member;
  final Json? checkin;
  final Json? log;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final name = '${member['name'] ?? ''}';
    final here = checkin != null;
    final goal = log?['goal_progress'];
    return AppCard(
      padding: const EdgeInsets.all(16),
      onTap: () => context.push(AppRoutes.athlete(name)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PersonRow(
            member,
            sub: '${member['sport'] ?? ''}',
            end: here
                ? const Icon(
                    Icons.check_circle_rounded,
                    color: Tw.emerald500,
                    semanticLabel: 'Checked in',
                  )
                : null,
          ),
          const SizedBox(height: 14),
          TodayAnswers(checkin, name: name),
          const SizedBox(height: 12),
          NoteSignals(checkin?['text_analysis']),
          if (log case final l?) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Last: ${l['workout_type'] ?? 'workout'}, ${Fmt.ago(rowTime(l)).toLowerCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tx(13.5, Tw.gray400),
                  ),
                ),
                if (goal != null) ...[
                  const SizedBox(width: 8),
                  Tag('$goal', colour: goalColour(goal)),
                ],
              ],
            ),
            const SizedBox(height: 12),
          ],
          AttendanceRow(name),
          const SizedBox(height: 8),
          QuietButton(
            'Log a session',
            icon: Icons.edit_note_rounded,
            onTap: onLog,
          ),
        ],
      ),
    );
  }
}
