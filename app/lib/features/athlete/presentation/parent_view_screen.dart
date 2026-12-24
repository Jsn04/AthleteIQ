import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/utils/format.dart';
import '../../../core/ui/nav.dart';
import '../../../core/ui/polling.dart';
import '../../../core/ui/trend_chart.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../../core/ui/tab_shell.dart';
import '../../auth/application/auth_providers.dart';
import '../application/athlete_providers.dart';
import 'weekly_report_screen.dart';
import 'widgets/athlete_cards.dart';
import 'widgets/member_cards.dart';
import 'widgets/mental_recharge_card.dart';

/// A parent's first tab: how their child is, and what to do at home.
class ParentViewScreen extends ConsumerStatefulWidget {
  const ParentViewScreen({super.key});

  @override
  ConsumerState<ParentViewScreen> createState() => _ParentViewScreenState();
}

class _ParentViewScreenState extends ConsumerState<ParentViewScreen>
    with Polling {
  String get _name => ref.read(sessionProvider)?.athleteName ?? '';

  @override
  void poll() => refreshAthlete(ref, _name);

  Future<void> _refresh() async {
    poll();
    await ref.read(historyProvider(_name).future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final child = me.athleteName;
    final loaded = ref.watch(historyProvider(child));
    final insight = ref.watch(insightProvider(child)).value;
    final record = ref.watch(recordProvider(child));

    final week = lastWeek(loaded.value ?? const []);
    // The server answers an empty history for a name it does not know, so
    // the squad list decides whether this child exists.
    final missing =
        loaded.hasValue &&
        week.isEmpty &&
        record.hasValue &&
        record.value == null;
    final latest = week.firstOrNull;
    final active = <Json>[
      for (final i in ref.watch(injuriesProvider(child)).value ?? const [])
        if (i['status'] == 'active' || i['status'] == 'recovering') i,
    ];

    return AppPage(
      title: Fmt.firstName(child),
      sub: 'How your child is doing',
      onRefresh: _refresh,
      children: [
        if (!loaded.hasValue)
          loaded.hasError && !loaded.isLoading
              ? LoadFailed(onRetry: _refresh)
              : const PageSkeleton()
        else if (missing)
          Empty(
            icon: Icons.person_search_rounded,
            colour: Tw.purple500,
            title: "We can't find $child",
            text: 'Check the spelling with the academy. It has to match the name they have on file.',
            action: 'Try another name',
            onTap: () => logout(ref),
          )
        else ...[
          _hero(child, insight, latest),
          const Gap(12),
          AppCard(
            padding: const EdgeInsets.all(16),
            onTap: () => showWeeklyReport(context, child),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Tw.indigo500.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(Icons.assessment_outlined, color: Tw.indigo400),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Weekly report',
                        style: tx(16, Tw.ink, weight: bold, height: 1.3),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Energy, attendance, load and what comes next',
                        style: tx(13, Tw.gray500, height: 1.4),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Tw.gray600),
              ],
            ),
          ),
          if (active.isNotEmpty) ...[
            const Gap(26),
            const SectionLabel('Injuries to look after'),
            const Gap(12),
            InjuryHistory(active),
          ],
          const Gap(26),
          const SectionLabel('Help at home'),
          const Gap(12),
          _HomeRecovery(canAsk: week.isNotEmpty),
          const Gap(12),
          MentalRechargeCard(
            latest: latest,
            onOpen: () => TabShell.go(context, 1),
          ),
          if (latest != null) ...[
            const Gap(26),
            const SectionLabel('This week'),
            const Gap(12),
            AppCard(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
              child: TrendChart(
                rows: chartRows(week),
                height: 220,
                axis: 20,
                series: [
                  for (final m in Metric.all) Series(m.label, m.key, m.track),
                ],
              ),
            ),
            const Gap(12),
            RecentCheckins(week, most: 7),
          ],
        ],
      ],
    );
  }

  Widget _hero(String child, Json? insight, Json? latest) {
    final value = readinessOf(insight);
    final level = readyLevel(value);
    final message = said(insight?['athlete_message']);
    final word = switch (Tw.riskKey(level)) {
      _ when value == null =>
        latest == null
            ? 'Waiting for a first check-in'
            : 'Working out the score',
      'green' => 'Fresh and ready',
      'yellow' => 'A little tired',
      'red' => 'Needs rest',
      _ => 'Their score today',
    };
    return Stage(
      light: value == null ? const Color(0xFFC084FC) : Stage.risk(level),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        children: [
          Text('Ready to train', style: tx(15, Stage.muted, weight: semibold)),
          const SizedBox(height: 14),
          Dial(
            value: value,
            colour: Stage.risk(level),
            size: 176,
            stroke: 13,
            track: Stage.track,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Figure(value ?? '–', style: score(70, Colors.white)),
                Text(
                  'out of 100',
                  textScaler: TextScaler.noScaling,
                  style: tx(13, Stage.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            word,
            textAlign: TextAlign.center,
            style: tx(21, Colors.white, weight: bold, tracking: tight),
          ),
          if (message != null) ...[
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: tx(14.5, Stage.muted, height: 1.5),
            ),
          ],
          if (latest != null) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                for (final m in Metric.all)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${latest[m.key] ?? '–'}',
                          style: score(28, Colors.white),
                        ),
                        const SizedBox(height: 3),
                        Text(m.label, style: tx(12, Stage.muted)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Steps to try at home, written on request.
class _HomeRecovery extends ConsumerWidget {
  const _HomeRecovery({required this.canAsk});

  final bool canAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asked = ref.watch(homeRecoveryProvider);
    final advice = asked.value;
    final steps = rowsOf(advice?['exercises']);
    final message = said(advice?['coach_message']);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Label('Recovery at home', size: 12, icon: Icons.home_outlined),
          const SizedBox(height: 8),
          Text(
            !canAsk
                ? 'Come back after their first check-in.'
                : advice == null
                ? 'A few simple exercises, picked for how they are today.'
                : message ??
                      (steps.isEmpty
                          ? 'All good. Nothing extra needed at home today.'
                          : 'Try these this evening.'),
            style: tx(14.5, Tw.gray400, height: 1.5),
          ),
          if (asked.isLoading)
            for (var i = 0; i < 3; i++)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Shimmer(height: 72),
              )
          else
            for (final (i, s) in steps.indexed) ...[
              i == 0
                  ? const SizedBox(height: 14)
                  : Divider(height: 29, color: Tw.gray700),
              _step(i, s),
            ],
          if (canAsk) ...[
            const SizedBox(height: 16),
            AppButton(
              advice == null ? 'Get exercises' : 'Ask again',
              onTap: () => ref.read(homeRecoveryProvider.notifier).ask(),
              busy: asked.isLoading,
              fill: advice == null ? Tw.emerald600 : Tw.gray850,
              wide: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _step(int i, Json s) {
    final how = Fmt.prose(s['how']), why = Fmt.prose(s['why']);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Tw.emerald500.withValues(alpha: .14),
            shape: BoxShape.circle,
          ),
          child: Text('${i + 1}', style: score(17, Tw.emerald400)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${s['name'] ?? ''}',
                      style: tx(15, Tw.ink, weight: semibold, height: 1.35),
                    ),
                  ),
                  Text('${s['duration'] ?? ''}', style: tx(13, Tw.gray500)),
                ],
              ),
              if (how.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(how, style: tx(14, Tw.gray300, height: 1.5)),
                ),
              if (why.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(why, style: tx(13, Tw.gray500, height: 1.5)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
