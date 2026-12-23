import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/utils/format.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/polling.dart';
import '../../../core/web/trend_chart.dart';
import '../../../core/web/web_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../../messages/presentation/chat_panel.dart';
import '../application/athlete_providers.dart';
import 'widgets/athlete_cards.dart';
import 'widgets/member_cards.dart';
import 'widgets/profile_form.dart';

/// The athlete's own page: `/athlete-dashboard` on the website.
class AthleteDashboardScreen extends ConsumerStatefulWidget {
  const AthleteDashboardScreen({super.key});

  @override
  ConsumerState<AthleteDashboardScreen> createState() =>
      _AthleteDashboardScreenState();
}

class _AthleteDashboardScreenState extends ConsumerState<AthleteDashboardScreen>
    with Polling {
  bool _editing = false;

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
    final name = me.athleteName;
    final loaded = ref.watch(historyProvider(name));
    final insight = ref.watch(insightProvider(name)).value;
    final risk = ref.watch(riskProvider(name)).value;
    final injuries = ref.watch(injuriesProvider(name)).value ?? const [];
    final record = ref.watch(recordProvider(name)).value;

    if (!loaded.hasValue) {
      return WebPage(
        onRefresh: _refresh,
        children: [
          if (loaded.hasError && !loaded.isLoading)
            LoadFailed(onRetry: _refresh)
          else
            const PageSkeleton(),
        ],
      );
    }

    final week = lastWeek(loaded.value!);
    final missingParent =
        record != null && '${record['parent_phone'] ?? ''}'.trim().isEmpty;

    return WebPage(
      onRefresh: _refresh,
      children: [
        _header(me, insight, record),
        const Gap(32),
        PairGrid(children: headlineCards(insight, risk, week.length)),
        const Gap(32),
        if (record != null && (missingParent || _editing)) ...[
          ProfileForm(
            record: record,
            onSaved: () => setState(() => _editing = false),
          ),
          const Gap(32),
        ],
        if (week.isEmpty)
          WebCard(
            padding: const EdgeInsets.all(48),
            child: Column(
              children: [
                Text(
                  'Ready to start?',
                  textAlign: TextAlign.center,
                  style: tx(30, Colors.white, weight: black, tracking: tight),
                ),
                const SizedBox(height: 8),
                Text(
                  'Submit your first daily check-in to see your performance metrics.',
                  textAlign: TextAlign.center,
                  style: tx(14, Tw.gray400),
                ),
                const SizedBox(height: 32),
                WebButton(
                  'Launch Check-in →',
                  onTap: () => context.push(AppRoutes.checkIn),
                  fill: Tw.indigo600,
                  size: 14,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                ),
              ],
            ),
          )
        else ...[
          if (insight?['score'] is num) ...[
            ReadinessCard(insight!, workload: _workload(risk)),
            const Gap(24),
          ],
          WebCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Label('🤖 Recovery Insight', colour: Tw.blue400),
                const SizedBox(height: 12),
                if (said(insight?['insight']) case final text?)
                  Text(
                    '"$text"',
                    style: tx(14, Tw.gray200, italic: true, height: relaxed),
                  )
                else
                  Text(
                    'Gathering wellness patterns...',
                    style: tx(14, Tw.gray500, italic: true),
                  ),
              ],
            ),
          ),
          const Gap(24),
          InjuryPrediction(risk),
          const Gap(24),
          WebCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Label('Weekly Trend', size: 12),
                const SizedBox(height: 24),
                TrendChart(
                  rows: chartRows(week.take(7)),
                  series: const [
                    Series('Energy', 'energy', Tw.blue500),
                    Series('Sleep', 'sleep', Tw.indigo500),
                    Series('Soreness', 'soreness', Tw.rose500),
                    Series('Mood', 'mood', Tw.amber500),
                  ],
                ),
              ],
            ),
          ),
          const Gap(24),
          AveragesCard(week),
          const Gap(24),
          RecentCheckins(week),
          if (injuries.isNotEmpty) ...[const Gap(24), InjuryHistory(injuries)],
        ],
      ],
    );
  }

  Widget _header(Session me, Json? insight, Json? record) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Opacity(opacity: .8, child: WebLogo()),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RisingTitle(
                  'Hey ${Fmt.firstName(me.athleteName)}',
                  style: tx(30, Colors.white, weight: black, tracking: tight),
                ),
                const SizedBox(height: 4),
                Label(
                  '${me.sport.isEmpty ? 'Elite Squad' : me.sport} · My Wellness Portal',
                  weight: bold,
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (insight != null) RiskBadge('${insight['risk'] ?? ''}'),
          WebButton(
            '+ Check-in',
            onTap: () => context.push(AppRoutes.checkIn),
            fill: Tw.emerald600,
          ),
          WebButton(
            '🧘 Meditate',
            onTap: () => context.push(AppRoutes.meditation),
            fill: Tw.indigo600,
          ),
          WebButton(
            '💬 Messages',
            onTap: () => showChat(context, me.athleteName),
            fill: Tw.purple600,
          ),
          WebButton(
            '👤 Profile',
            onTap: record == null
                ? () => ref.invalidate(recordProvider(me.athleteName))
                : () => _profile(record),
            fill: Tw.gray800,
            border: Tw.gray700,
          ),
          WebButton(
            'Logout',
            onTap: () => logout(ref),
            fill: Tw.gray800,
            colour: Tw.gray400,
            border: Tw.gray700,
          ),
        ],
      ),
    ],
  );

  String? _workload(Json? risk) {
    final tier = (risk?['metrics'] as Map?)?['risk_tier'];
    return tier == null ? null : 'Workload: $tier · ACWR ${risk!['acwr']}';
  }

  void _profile(Json record) => showProfile(
    context,
    rows: [
      ('Name', record['name']),
      ('Sport', record['sport']),
      ('Age', record['age']),
      ("Parent's Name", record['parent_name']),
      ("Parent's Phone", record['parent_phone']),
    ],
    onEdit: () => setState(() => _editing = true),
  );
}
