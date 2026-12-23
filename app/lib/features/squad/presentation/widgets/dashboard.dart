import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/score_ring.dart';
import '../../../../core/ui/tab_shell.dart';
import '../../../../core/widgets/motion.dart' show PressScale;
import '../../../athlete/application/athlete_providers.dart';
import '../../../messages/application/messages_providers.dart';
import '../../../profile/presentation/widgets/athlete_avatar.dart';
import '../../application/attention.dart';
import '../../application/squad_providers.dart';
import 'people_sheet.dart';

/// The parts of the coach's home: who to look at, what everyone should do
/// today, how the squad feels and what is waiting.

/// Everybody at risk or short of rest, worst first, each with the reason.
class LookFirst extends ConsumerStatefulWidget {
  const LookFirst({super.key});

  @override
  ConsumerState<LookFirst> createState() => _LookFirstState();
}

class _LookFirstState extends ConsumerState<LookFirst> {
  static const _most = 4;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(attentionProvider);
    final squad = ref.watch(squadProvider);
    // Until every score is in, "nobody" would be a guess.
    final reading = squad.any((a) {
      final name = '${a['name']}';
      return !ref.watch(insightProvider(name)).hasValue ||
          !ref.watch(riskProvider(name)).hasValue;
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: SectionLabel('Look here first')),
            if (reading)
              Text('Checking scores', style: tx(13, Tw.gray500))
            else if (people.isNotEmpty)
              Text(
                '${people.length} of ${squad.length}',
                style: tx(13, Tw.gray500),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (people.isEmpty)
          AppCard(
            child: Row(
              children: [
                Icon(
                  reading
                      ? Icons.hourglass_empty_rounded
                      : Icons.verified_user_outlined,
                  size: 24,
                  color: reading ? Tw.gray500 : Tw.emerald500,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    reading
                        ? "Reading everyone's scores"
                        : 'Nobody is at risk right now',
                    style: tx(15, Tw.ink, weight: semibold, height: 1.4),
                  ),
                ),
              ],
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                for (final (i, p)
                    in people.take(_all ? people.length : _most).indexed) ...[
                  if (i > 0) Divider(height: 1, color: Tw.gray700),
                  _Look(p, key: ValueKey(p.athlete['id'])),
                ],
              ],
            ),
          ),
        if (people.length > _most) ...[
          const SizedBox(height: 10),
          QuietButton(
            _all ? 'Show fewer' : 'Show all ${people.length}',
            onTap: () => setState(() => _all = !_all),
          ),
        ],
      ],
    );
  }
}

class _Look extends StatelessWidget {
  const _Look(this.one, {super.key});

  final Attention one;

  @override
  Widget build(BuildContext context) {
    final name = '${one.athlete['name']}';
    final red = one.level == 'red';
    return PressScale(
      onTap: () {
        ScoreRing.opened.value = null;
        context.push(AppRoutes.athlete(name));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Dial(
              value: 100,
              colour: red ? Tw.rose500 : Tw.amber500,
              size: 52,
              stroke: 3.5,
              child: AthleteAvatar(one.athlete, size: 38),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(name, style: tx(16, Tw.ink, weight: bold)),
                      Tag(
                        one.cause,
                        colour: red ? Tw.rose400 : Tw.amber400,
                        dot: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(one.reason, style: tx(14, Tw.gray400, height: 1.4)),
                  const SizedBox(height: 3),
                  Text(
                    one.advice,
                    style: tx(14, Tw.ink, weight: semibold, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Icon(Icons.chevron_right_rounded, color: Tw.gray600),
            ),
          ],
        ),
      ),
    );
  }
}

/// The squad split by what each should do today, as one bar and its parts.
class PlanToday extends ConsumerWidget {
  const PlanToday({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(dayPlanProvider);
    final parts = [
      ('Train as planned', plan.train, Tw.emerald500),
      ('Go easier', plan.easier, Tw.amber500),
      ('Rest', plan.rest, Tw.rose500),
      ('No check-in or score yet', plan.waiting, Tw.gray600),
    ];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Label(
            "Today's training",
            size: 12,
            icon: Icons.fitness_center_rounded,
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: OnSeen(
                builder: (_, t, _) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: t.clamp(.01, 1),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (_, people, colour) in parts)
                          if (people.isNotEmpty)
                            Expanded(
                              flex: people.length,
                              child: Container(
                                margin: const EdgeInsets.only(right: 2),
                                color: colour,
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final (label, people, colour) in parts)
            PressScale(
              onTap: people.isEmpty
                  ? null
                  : () => showPeople(context, label, people),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  children: [
                    Icon(Icons.circle, size: 11, color: colour),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(label, style: tx(15, Tw.ink, height: 1.35)),
                    ),
                    Figure(
                      people.length,
                      style: score(24, people.isEmpty ? Tw.gray600 : Tw.ink),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: people.isEmpty ? Colors.transparent : Tw.gray600,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The average of today's answers across the squad.
class SquadFeels extends ConsumerWidget {
  const SquadFeels({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checkins = ref.watch(checkinsProvider);
    final rows = [
      for (final a in ref.watch(squadProvider)) ?checkins[norm(a['name'])],
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Label(
              'How the squad feels today',
              size: 12,
              icon: Icons.favorite_outline_rounded,
            ),
            const SizedBox(height: 4),
            Text(
              'Average of ${rows.length} check-in${rows.length == 1 ? '' : 's'}, out of 10',
              style: tx(13, Tw.gray500),
            ),
            for (final m in Metric.all) _line(m, rows),
          ],
        ),
      ),
    );
  }

  Widget _line(Metric m, List<Json> rows) {
    final given = [
      for (final r in rows)
        if (r[m.key] is num) r[m.key] as num,
    ];
    if (given.isEmpty) return const SizedBox.shrink();
    final average = given.reduce((a, b) => a + b) / given.length;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          MetricIcon(m, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Text(m.label, style: tx(14, Tw.gray400)),
                    Text(
                      m.wordFor(average.round()),
                      style: tx(14, Tw.ink, weight: semibold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                GrowBar(value: average / 10, colour: m.track),
              ],
            ),
          ),
          SizedBox(
            width: 46,
            child: Align(
              alignment: Alignment.centerRight,
              child: Figure(
                average.toStringAsFixed(1),
                style: score(24, Tw.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Unread messages, and the way to every athlete.
class HomeLinks extends ConsumerWidget {
  const HomeLinks({super.key});

  static const _athletes = 1, _inbox = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider);
    return Group(
      children: [
        if (unread > 0)
          RowTile(
            '$unread unread message${unread == 1 ? '' : 's'}',
            icon: Icons.chat_bubble_outline_rounded,
            sub: 'Open your inbox',
            onTap: () => TabShell.go(context, _inbox),
          ),
        RowTile(
          'All athletes',
          icon: Icons.groups_outlined,
          sub: "Everyone's answers and scores today",
          onTap: () => TabShell.go(context, _athletes),
        ),
      ],
    );
  }
}
