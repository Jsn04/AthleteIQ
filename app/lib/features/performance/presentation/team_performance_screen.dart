import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/nav.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart' show LoadFailed;
import '../application/performance_providers.dart';
import '../data/performance.dart';
import 'squad_results.dart';

/// Whether the training is working, for the whole team. Each athlete's
/// detail stays on their own page.
class TeamPerformanceScreen extends ConsumerStatefulWidget {
  const TeamPerformanceScreen({super.key});

  @override
  ConsumerState<TeamPerformanceScreen> createState() =>
      _TeamPerformanceScreenState();
}

class _TeamPerformanceScreenState extends ConsumerState<TeamPerformanceScreen> {
  String? _saved;

  Future<void> _refresh() async {
    ref.invalidate(teamPerformanceProvider);
    await ref
        .read(teamPerformanceProvider.future)
        .then((_) {}, onError: (_) {});
  }

  Future<void> _time(TeamPerformance all, [TeamLine? first]) async {
    if (!requireAccess(ref)) return;
    final said = await showSquadResults(context, all, first: first);
    if (said == null || !mounted) return;
    setState(() => _saved = said);
    ref
      ..invalidate(teamPerformanceProvider)
      ..invalidate(performanceProvider);
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(teamPerformanceProvider);
    final all = loaded.value;
    final team = all?.team ?? const <TeamLine>[];
    List<TeamLine> of(String g) => [
      for (final t in team)
        if (t.group == g) t,
    ];
    final none = of('none');
    return AppPage(
      title: 'Performance Management',
      sub: 'Is the training working?',
      onRefresh: _refresh,
      children: [
        if (all == null)
          loaded.isLoading
              ? const PageSkeleton()
              : LoadFailed(onRetry: _refresh)
        else if (team.isEmpty)
          const Empty(
            icon: Icons.trending_up_rounded,
            title: 'Nobody here yet',
            text: 'Add athletes to see how they are doing.',
          )
        else ...[
          Row(
            children: [
              for (final (i, (label, group, colour)) in [
                ('Improving', 'improving', Tw.emerald400),
                ('Steady', 'steady', Tw.indigo400),
                ('Slipping', 'slipping', Tw.rose400),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 16,
                    ),
                    child: Column(
                      children: [
                        Figure(of(group).length, style: score(44, colour)),
                        FittedBox(
                          child: Text(label, style: tx(14, Tw.gray400)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const Gap(12),
          AppButton(
            'Time the squad',
            icon: Icons.timer_outlined,
            onTap: () => _time(all),
            fill: Tw.indigo600,
            wide: true,
          ),
          if (_saved case final s?) ...[
            const Gap(12),
            Text(
              s,
              textAlign: TextAlign.center,
              style: tx(15, Tw.emerald400, weight: semibold),
            ),
          ],
          if (none.length == team.length) ...[
            const Gap(16),
            Text(
              'Time the squad today, and again in a week or two. This page then shows who is getting faster and who needs help.',
              style: tx(15, Tw.gray400, height: 1.5),
            ),
          ],
          for (final (label, group, colour) in [
            ('Slipping', 'slipping', Tw.rose500),
            ('Improving', 'improving', Tw.emerald500),
            ('Steady', 'steady', Tw.indigo500),
          ])
            if (of(group).isNotEmpty) ...[
              const Gap(26),
              SectionLabel(label),
              const Gap(12),
              for (final t in of(group)) ...[_Line(t, colour), const Gap(10)],
            ],
          if (none.isNotEmpty) ...[
            const Gap(26),
            const SectionLabel('Not enough results yet'),
            const Gap(4),
            Text(
              'Two results of the same kind show a change.',
              style: tx(14, Tw.gray500, height: 1.4),
            ),
            const Gap(12),
            AppCard(
              padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
              child: Column(
                children: [
                  for (final (i, t) in none.indexed) ...[
                    if (i > 0) Divider(height: 1, color: Tw.gray700),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                context.push(AppRoutes.athlete(t.name)),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                t.results == 0
                                    ? t.name
                                    : '${t.name}  ·  ${t.results} so far',
                                style: tx(15, Tw.ink, weight: semibold),
                              ),
                            ),
                          ),
                        ),
                        AppButton(
                          'Add',
                          onTap: () => _time(all, t),
                          colour: Tw.indigo400,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.t, this.colour);

  final TeamLine t;
  final Color colour;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
    onTap: () => context.push(AppRoutes.athlete(t.name)),
    child: Row(
      children: [
        Icon(
          switch (t.group) {
            'improving' => Icons.trending_up_rounded,
            'slipping' => Icons.trending_down_rounded,
            _ => Icons.trending_flat_rounded,
          },
          color: colour,
          size: 30,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(t.name, style: tx(16.5, Tw.ink, weight: bold)),
                  Tag(t.title, colour: Tw.risk(t.level, none: Tw.gray400)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                t.headline,
                style: tx(15, Tw.ink, weight: semibold, height: 1.4),
              ),
              const SizedBox(height: 2),
              Text(t.text, style: tx(14, Tw.gray400, height: 1.4)),
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: Tw.gray600),
      ],
    ),
  );
}
