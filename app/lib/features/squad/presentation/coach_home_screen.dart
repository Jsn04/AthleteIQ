import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../profile/presentation/widgets/change_password.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/ping_dot.dart';
import '../../../core/ui/polling.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart' show LoadFailed;
import '../../auth/application/auth_providers.dart';
import '../../performance/application/performance_providers.dart';
import '../../performance/presentation/team_performance_card.dart';
import '../application/squad_providers.dart';
import 'widgets/add_athlete.dart';
import 'widgets/dashboard.dart';
import 'widgets/quick_actions.dart';
import 'widgets/session_time_modal.dart';
import 'widgets/squad_today.dart';

/// A coach's first tab: the squad at a glance, who needs a look before
/// training, and what each should do. Everybody is on the next tab.
class CoachHomeScreen extends ConsumerStatefulWidget {
  const CoachHomeScreen({super.key});

  @override
  ConsumerState<CoachHomeScreen> createState() => _CoachHomeScreenState();
}

class _CoachHomeScreenState extends ConsumerState<CoachHomeScreen>
    with Polling {
  String? _answers;

  @override
  void poll() {
    refreshSquad(ref);
    ref.invalidate(teamPerformanceProvider);
  }

  @override
  void initState() {
    super.initState();
    // A verdict only changes when somebody checks in, so the AI is asked
    // again then and not on every poll.
    ref.listenManual(todayProvider, (_, now) {
      if (!now.hasValue || now.isLoading) return;
      final text = jsonEncode(now.value);
      if (_answers != null && _answers != text) refreshVerdicts(ref);
      _answers = text;
    });
    ref.listenManual(sessionStatusProvider, fireImmediately: true, (_, now) {
      final status = now.value;
      if (status == null || now.isLoading || status['session_time'] != null) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _askTime());
    });
  }

  Future<void> _askTime() async {
    if (!mounted ||
        ref.read(askedSessionTimeProvider) ||
        (ref.read(sessionProvider)?.sessionTime ?? '').isNotEmpty ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return;
    }
    ref.read(askedSessionTimeProvider.notifier).done();
    await showSessionTime(context);
  }

  Future<void> _refresh() async {
    poll();
    refreshVerdicts(ref);
    await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final roster = ref.watch(rosterProvider);
    final squad = ref.watch(squadProvider);
    final sport = me.coachSport;

    return AppPage(
      title: me.academyName.isEmpty ? 'Your squad' : me.academyName,
      sub:
          '${DateFormat('EEEE d MMMM').format(DateTime.now())}  ·  ${sport.isEmpty ? 'All sports' : sport}',
      lazy: true,
      onRefresh: _refresh,
      children: [
        if (!roster.hasValue)
          roster.hasError ? LoadFailed(onRetry: _refresh) : const PageSkeleton()
        else if (squad.isEmpty)
          Empty(
            icon: Icons.groups_rounded,
            title: sport.isEmpty
                ? 'Build your squad'
                : 'No $sport athletes yet',
            text: 'Add an athlete yourself, or let them make their own profile from the sign-in page on this phone.',
            action: 'Add an athlete',
            onTap: () => showAddAthlete(context, ref),
          )
        else ...[
          const FirstPasswordCard(key: ValueKey('password')),
          const SquadToday(key: ValueKey('today')),
          const Gap(12),
          const _Reminder(key: ValueKey('reminder')),
          const Gap(14),
          const LookFirst(key: ValueKey('first')),
          const Gap(22),
          const TeamPerformanceCard(key: ValueKey('performance')),
          const Gap(12),
          const PlanToday(key: ValueKey('plan')),
          const Gap(12),
          const SquadFeels(key: ValueKey('feels')),
          const HomeLinks(key: ValueKey('links')),
        ],
      ],
    );
  }
}

/// Today's session is over and nobody has written it down.
class _Reminder extends ConsumerWidget {
  const _Reminder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionStatusProvider).value;
    final level = s?['reminder_level'] ?? 'none';
    if (s == null || level == 'none' || s['logged_today'] == true) {
      return const SizedBox.shrink();
    }
    final fill = level == 'urgent' ? Tw.rose500 : Tw.amber500;
    final time = s['session_time'];
    final missed = (s['sessions_not_logged'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        onTap: () => logSession(context, ref),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: PingDot(colour: fill, size: 11),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Log today's session",
                    style: tx(15, Tw.ink, weight: bold, height: 1.3),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (time is Map)
                        'It ran ${time['start']} to ${time['end']}',
                      if (missed > 0) '$missed missing this week',
                    ].join('  ·  '),
                    style: tx(13, Tw.gray500, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.chevron_right_rounded, color: Tw.gray600),
          ],
        ),
      ),
    );
  }
}
