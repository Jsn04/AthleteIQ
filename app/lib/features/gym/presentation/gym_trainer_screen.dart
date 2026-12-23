import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/json.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/polling.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';
import '../../squad/presentation/widgets/athlete_parts.dart';
import '../../squad/presentation/widgets/portal_header.dart';
import 'widgets/gym_log_modal.dart';
import 'widgets/gym_parts.dart';

/// The trainer's page: `/gym-dashboard` on the website.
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
    if (!roster.hasValue) {
      return WebPage(
        onRefresh: _refresh,
        children: [
          if (roster.hasError)
            LoadFailed(onRetry: _refresh)
          else
            SizedBox(
              height: MediaQuery.sizeOf(context).height * .7,
              child: const Center(child: Spinner()),
            ),
        ],
      );
    }
    final members = roster.value!;
    final checkins = ref.watch(checkinsProvider);
    final logs = ref.watch(gymSessionsProvider).value ?? const [];
    final marks = ref.watch(attendanceProvider).value ?? const {};
    final last = <String, Json>{};
    var today = 0;
    final now = DateTime.now();
    for (final l in logs) {
      last.putIfAbsent(norm(l['athlete_name']), () => l);
      if (DateUtils.isSameDay(rowTime(l), now)) today++;
    }
    final active = members
        .where((m) => checkins.containsKey(norm(m['name'])))
        .length;

    return WebPage(
      lazy: true,
      onRefresh: _refresh,
      children: [
        PortalHeader(
          key: const ValueKey('header'),
          role: 'Trainer',
          academy: me.academyName,
          live: now,
          links: [
            (
              'Manage Members',
              () => context.push(AppRoutes.athletes),
              null,
              true,
            ),
            (
              '📒 Training Log',
              () => context.push(AppRoutes.trainingLog),
              null,
              true,
            ),
            (
              '📋 Session Planner',
              () => context.push(AppRoutes.planner),
              null,
              true,
            ),
            (
              '🧘 Meditate',
              () => context.push(AppRoutes.meditation),
              null,
              true,
            ),
            ('💬 Messages', () => context.push(AppRoutes.messages), null, true),
          ],
        ),
        const Gap(32),
        PairGrid(
          key: const ValueKey('totals'),
          children: [
            StatCard(
              label: 'Total Members',
              value: members.length,
              colour: Colors.white,
            ),
            StatCard(
              label: 'Checked In Today',
              value: active,
              colour: Tw.emerald400,
            ),
            StatCard(
              label: 'Absent Today',
              value: marks.values.where((s) => s == 'absent').length,
              colour: Tw.rose400,
            ),
            StatCard(
              label: 'Sessions Logged',
              value: today,
              colour: Tw.purple400,
            ),
          ],
        ),
        const Gap(40),
        Text.rich(
          key: const ValueKey('members'),
          TextSpan(
            text: 'MEMBERS ',
            children: [
              TextSpan(
                text: '${members.length} members · $active checked in',
                style: tx(14, Tw.gray500, weight: bold),
              ),
            ],
          ),
          style: tx(20, Colors.white, weight: black, tracking: tight),
        ),
        const Gap(16),
        if (members.isEmpty)
          WebCard(
            padding: const EdgeInsets.all(48),
            child: Column(
              children: [
                Text('No members yet', style: tx(16, Tw.gray400, weight: bold)),
                const SizedBox(height: 8),
                Text(
                  'Add your first gym member to get started.',
                  textAlign: TextAlign.center,
                  style: tx(14, Tw.gray500),
                ),
                const SizedBox(height: 24),
                WebButton(
                  'Add Members →',
                  onTap: () => context.push(AppRoutes.athletes),
                  fill: Tw.purple600,
                  size: 14,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ],
            ),
          )
        else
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
            const Gap(16),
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
    final goal = log?['goal_progress'];
    final here = checkin != null;
    final (mark, word) = switch (goal) {
      'On Track' => ('✓', 'On Track'),
      'Progressing' => ('↑', 'Progress'),
      _ => ('!', 'Attention'),
    };
    return WebCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.push(AppRoutes.athlete(name)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Initial(name, colour: Tw.purple500, ink: Tw.purple400),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tx(16, Colors.white, weight: black),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          'Gym Member',
                          if ('${member['sport'] ?? ''}'.isNotEmpty)
                            '${member['sport']}',
                          if (member['age'] != null) 'Age ${member['age']}',
                        ].join(' · ').toUpperCase(),
                        style: tx(12, Tw.gray500, weight: bold),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Row(
                  children: [
                    if (goal != null && here) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Tw.gray900,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Tw.gray700),
                        ),
                        child: Column(
                          children: [
                            Text(
                              mark,
                              style: tx(20, goalColour(goal), weight: black),
                            ),
                            Label(word, weight: bold, tracking: 0),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Tag(
                      here ? '✓ Checked In' : 'Not Checked In',
                      colour: here ? Tw.emerald400 : Tw.gray500,
                      fill: here ? null : Tw.gray700.withValues(alpha: .3),
                      border: here ? null : Tw.gray700,
                      radius: 8,
                      weight: black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TodayAnswers(checkin, name: name),
          const SizedBox(height: 16),
          NoteSignals(checkin?['text_analysis']),
          AttendanceRow(name),
          if (log case final l?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  if (l['workout_type'] != null)
                    SmallTag('${l['workout_type']}', Tw.purple400),
                  if (l['session_duration'] != null)
                    SmallTag(
                      '${l['session_duration']} min',
                      Tw.gray400,
                      plain: true,
                    ),
                  if (l['intensity'] != null)
                    SmallTag(
                      '${l['intensity']}',
                      intensityColour(l['intensity']),
                    ),
                  for (final p in parts(l))
                    SmallTag(p, Tw.gray400, plain: true),
                ],
              ),
            ),
          const SizedBox(height: 12),
          WebButton(
            '+ Log Session',
            onTap: onLog,
            colour: Tw.purple400,
            border: Tw.purple500.withValues(alpha: .4),
            weight: black,
            wide: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ],
      ),
    );
  }
}
