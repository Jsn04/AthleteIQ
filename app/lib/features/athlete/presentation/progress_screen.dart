import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/ui/trend_chart.dart';
import '../../auth/application/auth_providers.dart';
import '../../gym/presentation/widgets/gym_parts.dart';
import '../../performance/application/performance_providers.dart';
import '../../performance/presentation/performance_card.dart';
import '../application/athlete_providers.dart';
import '../data/plain_words.dart' show plainSummary;
import 'widgets/athlete_cards.dart';
import 'widgets/member_cards.dart';

/// Everything over time: the lines, the averages, the load and the past.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  /// Seven days or thirty.
  bool _month = false;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final name = me.athleteName;
    final loaded = ref.watch(historyProvider(name));
    final insight = ref.watch(insightProvider(name)).value;
    final risk = ref.watch(riskProvider(name)).value;
    final injuries = ref.watch(injuriesProvider(name)).value ?? const [];

    Future<void> refresh() async {
      refreshAthlete(ref, name);
      ref.invalidate(performanceProvider(name));
      await ref
          .read(historyProvider(name).future)
          .then((_) {}, onError: (_) {});
    }

    final own = <Json>[], logs = <Json>[];
    for (final r in loaded.value ?? const <Json>[]) {
      (r['logged_by'] == 'trainer' ? logs : own).add(r);
    }
    final shown = _month ? own : lastWeek(own);
    final cards = headlineCards(insight, risk, daysWith(lastWeek(own)));
    if (me.isGym) cards[2] = weekCard(logs, 'you');
    final latest = own.firstOrNull;
    // The assistant's words when it has some, or the answers put plainly.
    final noticed = insight == null || readinessOf(insight) == null
        ? null
        : said(insight['athlete_advice']) != null
        ? said(insight['athlete_message'])
        : null;

    return AppPage(
      title: 'Performance',
      sub: 'How you are doing over time',
      onRefresh: refresh,
      children: [
        if (!loaded.hasValue)
          loaded.hasError && !loaded.isLoading
              ? LoadFailed(onRetry: refresh)
              : const PageSkeleton()
        else if (own.isEmpty && logs.isEmpty)
          Empty(
            icon: Icons.show_chart_rounded,
            title: 'Nothing to plot yet',
            text: 'Your first check-in starts the line. After three we can show what is usual for you.',
            action: 'Check in',
            onTap: () => context.push(AppRoutes.checkIn),
          )
        else ...[
          PairGrid(children: cards),
          const Gap(12),
          AdviceCard(
            noticed ??
                (latest == null
                    ? null
                    : plainSummary(
                        latest,
                        today:
                            daysWith([
                              latest,
                              {'created_at': DateTime.now().toIso8601String()},
                            ]) ==
                            1,
                      )),
            adviceFor(insight, risk, latest),
          ),
          const Gap(12),
          PerformanceCard(name),
          const Gap(18),
          GlideBar(
            options: const ['7 days', '30 days'],
            picked: _month ? 1 : 0,
            onPick: (i) => setState(() => _month = i == 1),
          ),
          const Gap(14),
          if (shown.isNotEmpty) ...[
            AppCard(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Label('Wellness', size: 12),
                  ),
                  const SizedBox(height: 18),
                  TrendChart(
                    key: ValueKey(_month),
                    rows: chartRows(shown),
                    axis: 22,
                    dots: !_month,
                    series: [
                      for (final m in Metric.all)
                        Series(m.label, m.key, m.track),
                    ],
                  ),
                ],
              ),
            ),
            const Gap(12),
            AveragesCard(shown, days: _month ? 30 : 7),
            const Gap(12),
          ],
          if (own.isNotEmpty) ...[
            const Gap(26),
            const SectionLabel('Recent check-ins'),
            const Gap(12),
            RecentCheckins(own),
          ],
          if (logs.isNotEmpty) ...[
            const Gap(26),
            const SectionLabel('Sessions'),
            const Gap(12),
            SessionHistory(logs),
          ],
          if (injuries.isNotEmpty) ...[
            const Gap(26),
            const SectionLabel('Injuries'),
            const Gap(12),
            InjuryHistory(injuries),
          ],
        ],
      ],
    );
  }
}
