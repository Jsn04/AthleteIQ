import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/format.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/polling.dart';
import '../../../core/web/trend_chart.dart';
import '../../../core/web/web_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/athlete_providers.dart';
import 'weekly_report_screen.dart';
import 'widgets/athlete_cards.dart';
import 'widgets/mental_recharge_card.dart';

/// What a parent sees about their child: `/parent` on the website.
class ParentViewScreen extends ConsumerStatefulWidget {
  const ParentViewScreen({super.key});

  @override
  ConsumerState<ParentViewScreen> createState() => _ParentViewScreenState();
}

class _ParentViewScreenState extends ConsumerState<ParentViewScreen>
    with Polling {
  static const _pad = EdgeInsets.all(16);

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

    if (!loaded.hasValue) {
      return WebPage(
        onRefresh: _refresh,
        children: [
          _header(),
          const Gap(24),
          if (loaded.hasError && !loaded.isLoading)
            LoadFailed(onRetry: _refresh)
          else
            const PageSkeleton(),
        ],
      );
    }

    final week = lastWeek(loaded.value!);
    // The server answers an empty history for a name it does not know, so
    // the squad list decides whether this child exists.
    if (week.isEmpty && record.hasValue && record.value == null) {
      return _notFound(child);
    }

    final latest = week.firstOrNull;
    final active = <Json>[
      for (final i in ref.watch(injuriesProvider(child)).value ?? const [])
        if (i['status'] == 'active' || i['status'] == 'recovering') i,
    ];
    final message = said(insight?['athlete_message']);

    return WebPage(
      onRefresh: _refresh,
      children: [
        _header(),
        const Gap(24),
        _Tinted(
          colour: Tw.purple500,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Label(
                'Viewing Progress For',
                size: 12,
                weight: bold,
                colour: Tw.purple400,
              ),
              const SizedBox(height: 4),
              RisingTitle(child, style: tx(24, Colors.white, weight: black)),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (insight?['score'] is num) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Tw.gray800,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Tw.gray700),
                      ),
                      child: Column(
                        children: [
                          Figure(
                            insight!['score'],
                            style: tx(30, Colors.white, weight: black),
                          ),
                          const SizedBox(height: 4),
                          Text('Readiness', style: tx(12, Tw.gray500)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  RiskBadge(insight?['risk'] as String?),
                ],
              ),
            ],
          ),
        ),
        const Gap(20),
        if (message != null) ...[
          _Tinted(
            colour: Tw.blue500,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Label(
                  '🤖 Coach Message for $child',
                  size: 12,
                  weight: bold,
                  colour: Tw.blue400,
                ),
                const SizedBox(height: 8),
                Text(message, style: tx(14, Tw.gray200, height: relaxed)),
              ],
            ),
          ),
          const Gap(20),
        ],
        WebCard(
          padding: _pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('📊 Weekly Performance Report'),
              const SizedBox(height: 4),
              Text(
                'Full breakdown — energy, attendance, training load, and coach recommendations',
                style: tx(12, Tw.gray500),
              ),
              const SizedBox(height: 12),
              WebButton(
                'View Report →',
                onTap: () => showWeeklyReport(context, child),
                fill: Tw.indigo600,
                weight: black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
              ),
            ],
          ),
        ),
        const Gap(20),
        if (active.isNotEmpty) ...[_injuries(child, active), const Gap(20)],
        _HomeRecovery(canAsk: week.isNotEmpty),
        const Gap(20),
        MentalRechargeCard(
          latest: latest,
          onOpen: () => context.push(AppRoutes.meditation),
        ),
        const Gap(20),
        if (latest != null) ...[
          WebCard(
            padding: _pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Latest Activity', weight: semibold),
                const SizedBox(height: 16),
                PairGrid(
                  gap: 12,
                  children: [
                    for (final m in Metric.all)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Tw.gray700.withValues(alpha: .5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Figure(
                              latest[m.key],
                              style: tx(24, m.colour, weight: black),
                            ),
                            const SizedBox(height: 4),
                            Text(m.label, style: tx(12, Tw.gray500)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const Gap(20),
          WebCard(
            padding: _pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Wellness Progress', weight: semibold),
                const SizedBox(height: 20),
                TrendChart(
                  rows: chartRows(week),
                  height: 220,
                  axis: 20,
                  capitals: false,
                  series: [
                    for (final m in Metric.all) Series(m.label, m.key, m.track),
                  ],
                ),
              ],
            ),
          ),
          const Gap(20),
        ],
        _history(week),
      ],
    );
  }

  Widget _header() => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const WebLogo(height: 40),
            const SizedBox(height: 12),
            Text('Parent View · Live Updates', style: tx(12, Tw.gray400)),
          ],
        ),
      ),
      WebButton(
        'Logout',
        onTap: () => logout(ref),
        border: Tw.gray600,
        colour: Tw.gray400,
        weight: FontWeight.w400,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    ],
  );

  Widget _notFound(String child) => WebPage(
    pacer: false,
    children: [
      const Gap(140),
      Column(
        children: [
          const Text('🔍', style: TextStyle(fontSize: 48, height: 1)),
          const SizedBox(height: 16),
          Text('Athlete Not Found', style: tx(24, Colors.white, weight: black)),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              text: 'No records found for ',
              children: [
                TextSpan(
                  text: '"$child"',
                  style: tx(14, Colors.white, weight: bold),
                ),
                const TextSpan(text: '.'),
              ],
            ),
            textAlign: TextAlign.center,
            style: tx(14, Tw.gray400),
          ),
          const SizedBox(height: 24),
          WebButton(
            'Try Again',
            onTap: () => logout(ref),
            fill: Tw.purple600,
            size: 16,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
        ],
      ),
    ],
  );

  Widget _injuries(String child, List<Json> active) => _Tinted(
    colour: Tw.rose500,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Label(
          '🩹 Active Injuries — $child',
          size: 12,
          weight: bold,
          colour: Tw.rose400,
        ),
        const SizedBox(height: 4),
        for (final i in active)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Tw.gray800.withValues(alpha: .6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${i['body_part']} — ${i['injury_type']}',
                  style: tx(14, Colors.white, weight: black),
                ),
                const SizedBox(height: 2),
                Text(
                  'Logged ${i['date_occurred']}${'${i['notes'] ?? ''}'.isEmpty ? '' : ' · ${i['notes']}'}',
                  style: tx(12, Tw.gray400),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Tag(
                      '${i['severity'] ?? ''}',
                      colour: severityColour(i['severity']),
                      size: 12,
                      weight: black,
                      tracking: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusTag(i['status'], size: 12),
                  ],
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _history(List<Json> week) => WebCard(
    padding: _pad,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('History', weight: semibold),
        const SizedBox(height: 8),
        if (week.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('No history recorded yet.', style: tx(14, Tw.gray500)),
          ),
        for (final row in week)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    Fmt.date(rowTime(row)).replaceFirst(' ', '\n'),
                    style: tx(12, Tw.gray500),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: _day(row)),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _day(Json row) {
    final note = '${row['notes'] ?? ''}'.trim();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Tw.gray700.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Tw.gray600.withValues(alpha: .5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PairGrid(
            gap: 8,
            children: [
              for (final m in Metric.all)
                Column(
                  children: [
                    Text(
                      '${row[m.key] ?? '—'}',
                      style: tx(16, m.colour, weight: black),
                    ),
                    Text(m.label.toUpperCase(), style: tx(10, Tw.gray500)),
                  ],
                ),
            ],
          ),
          if (note.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Tw.gray600)),
              ),
              child: Text('"$note"', style: tx(12, Tw.gray400, italic: true)),
            ),
        ],
      ),
    );
  }
}

/// A card washed in one colour.
class _Tinted extends StatelessWidget {
  const _Tinted({required this.colour, required this.child});

  final Color colour;
  final Widget child;

  @override
  Widget build(BuildContext context) => WebCard(
    padding: const EdgeInsets.all(16),
    colour: colour.withValues(alpha: .1),
    border: colour.withValues(alpha: .2),
    child: child,
  );
}

/// Steps to try at home, written on request.
class _HomeRecovery extends ConsumerWidget {
  const _HomeRecovery({required this.canAsk});

  final bool canAsk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asked = ref.watch(homeRecoveryProvider);
    final advice = asked.value;
    return WebCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('🏠 Home Recovery Advice'),
          const SizedBox(height: 4),
          Text(
            'Steps to help your child recover at home',
            style: tx(12, Tw.gray500),
          ),
          const SizedBox(height: 12),
          WebButton(
            asked.isLoading
                ? '⏳ Loading...'
                : advice != null
                ? '🔄 Refresh'
                : '✨ Get Advice',
            onTap: asked.isLoading || !canAsk
                ? null
                : () => ref.read(homeRecoveryProvider.notifier).ask(),
            fill: Tw.green600,
          ),
          const SizedBox(height: 12),
          if (asked.isLoading)
            const Column(
              children: [
                Shimmer(height: 80),
                SizedBox(height: 12),
                Shimmer(height: 80),
                SizedBox(height: 12),
                Shimmer(height: 80),
              ],
            )
          else if (advice != null)
            ..._advice(advice)
          else
            Text(
              canAsk
                  ? 'Click "Get Advice" above to see recovery steps.'
                  : 'Check back after their first check-in.',
              style: tx(12, Tw.gray500),
            ),
        ],
      ),
    );
  }

  List<Widget> _advice(Json advice) {
    final tone = switch (advice['risk_level']) {
      'red' => (Tw.red500, Tw.red400),
      'yellow' => (Tw.yellow500, Tw.yellow400),
      _ => (Tw.green500, Tw.green400),
    };
    final message = said(advice['coach_message']);
    final steps = (advice['exercises'] as List? ?? const []).whereType<Map>();
    return [
      if (message != null)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 8, bottom: 4),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tone.$1.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tone.$1.withValues(alpha: .2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Label(
                "Coach's Message to Parents",
                size: 12,
                weight: bold,
                colour: tone.$2,
              ),
              const SizedBox(height: 8),
              Text(message, style: tx(14, Tw.gray200, height: relaxed)),
            ],
          ),
        ),
      if (steps.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            'Everything looks good! No home recovery needed today.',
            style: tx(14, Tw.gray500),
          ),
        ),
      for (final s in steps)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ExerciseBox(
            emoji: '🧘',
            name: '${s['name'] ?? ''}',
            nameColour: Tw.green400,
            duration: '${s['duration'] ?? ''}',
            children: [
              if ('${s['how'] ?? ''}'.isNotEmpty)
                Text.rich(
                  TextSpan(
                    text: 'How: ',
                    style: tx(14, Tw.gray500, weight: bold),
                    children: [
                      TextSpan(
                        text: Fmt.prose(s['how']),
                        style: tx(14, Tw.gray300),
                      ),
                    ],
                  ),
                ),
              if ('${s['why'] ?? ''}'.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: .05),
                      ),
                    ),
                  ),
                  child: Text(
                    '💡 ${Fmt.prose(s['why'])}',
                    style: tx(12, Tw.gray400, height: relaxed),
                  ),
                ),
            ],
          ),
        ),
    ];
  }
}
