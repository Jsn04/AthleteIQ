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
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../athlete/presentation/widgets/member_cards.dart';
import '../../athlete/presentation/widgets/profile_form.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../../messages/presentation/chat_panel.dart';
import 'widgets/gym_parts.dart';

/// The member's own page: `/gym-member-dashboard` on the website.
class GymMemberScreen extends ConsumerStatefulWidget {
  const GymMemberScreen({super.key});

  @override
  ConsumerState<GymMemberScreen> createState() => _GymMemberScreenState();
}

class _GymMemberScreenState extends ConsumerState<GymMemberScreen>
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

    final own = [
      for (final c in loaded.value!)
        if (c['logged_by'] == null) c,
    ];
    final logs = [
      for (final c in loaded.value!)
        if (c['logged_by'] == 'trainer') c,
    ];
    final missingPhone =
        record != null && '${record['parent_phone'] ?? ''}'.trim().isEmpty;
    final cards = headlineCards(insight, risk, own.length);
    cards[1] = StatCard(
      label: 'Recovery Risk',
      value: risk?['injury_risk_score'] == null
          ? '—'
          : '${risk!['injury_risk_score']}/100',
      colour: Tw.risk(risk?['risk_level'] as String?),
    );
    cards[2] = weekCard(logs, 'you');

    return WebPage(
      onRefresh: _refresh,
      children: [
        _header(me, insight, record),
        const Gap(32),
        PairGrid(children: cards),
        const Gap(32),
        if (record != null && (missingPhone || _editing)) ...[
          ProfileForm(
            record: record,
            gym: true,
            onSaved: () => setState(() => _editing = false),
          ),
          const Gap(32),
        ],
        if (own.isEmpty && logs.isEmpty)
          _start()
        else ...[
          if (insight?['score'] is num) ...[
            ReadinessCard(
              insight!,
              says: 'Trainer Says',
              workload: logs.isEmpty
                  ? null
                  : 'Last session: ${logs.first['workout_type'] ?? '—'} · ${logs.first['intensity'] ?? '—'}',
            ),
            const Gap(24),
          ],
          WebCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Label('🤖 Recovery Insight', colour: Tw.blue400),
                const SizedBox(height: 12),
                Text(
                  switch (said(insight?['insight'])) {
                    final text? => '"$text"',
                    _ => 'Gathering wellness patterns...',
                  },
                  style: tx(
                    14,
                    said(insight?['insight']) == null ? Tw.gray500 : Tw.gray200,
                    italic: true,
                    height: relaxed,
                  ),
                ),
              ],
            ),
          ),
          const Gap(24),
          InjuryPrediction(risk, title: '🛡️ Recovery Risk'),
          const Gap(24),
          if (logs.isNotEmpty) ...[_LastSession(logs.first), const Gap(24)],
          if (own.isNotEmpty) ...[
            WebCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Label('Weekly Trend', size: 12),
                  const SizedBox(height: 24),
                  TrendChart(
                    rows: chartRows(own.take(7)),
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
          ],
          AveragesCard(own.take(7).toList()),
          if (own.isNotEmpty) ...[const Gap(24), RecentCheckins(own)],
          if (logs.isNotEmpty) ...[const Gap(24), _History(logs)],
          if (injuries.isNotEmpty) ...[const Gap(24), InjuryHistory(injuries)],
        ],
      ],
    );
  }

  Widget _start() => WebCard(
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
          'Submit your first daily check-in so your trainer can plan your session.',
          textAlign: TextAlign.center,
          style: tx(14, Tw.gray400),
        ),
        const SizedBox(height: 32),
        WebButton(
          'Launch Check-in →',
          onTap: () => context.push(AppRoutes.checkIn),
          fill: Tw.indigo600,
          size: 14,
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
        ),
      ],
    ),
  );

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
                  '${me.sport.isEmpty ? 'General Fitness' : me.sport} · My Training Portal',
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
                : () => showProfile(
                    context,
                    rows: [
                      ('Name', record['name']),
                      ('Goals', record['sport']),
                      ('Age', record['age']),
                      ('Phone', record['parent_phone']),
                      ('Emergency Contact', record['parent_name']),
                    ],
                    onEdit: () => setState(() => _editing = true),
                  ),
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
}

class _LastSession extends StatelessWidget {
  const _LastSession(this.log);

  final Json log;

  @override
  Widget build(BuildContext context) {
    final goal = log['goal_progress'];
    final notes = '${log['notes'] ?? ''}'.trim();
    final minutes = log['session_duration'];
    return WebCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Label('Last Session · ${Fmt.date(rowTime(log))}', size: 12),
          const SizedBox(height: 24),
          PairGrid(
            gap: 12,
            children: [
              for (final (label, value, colour) in [
                ('Workout', log['workout_type'], Colors.white),
                (
                  'Duration',
                  minutes == null ? null : '$minutes min',
                  Colors.white,
                ),
                (
                  'Intensity',
                  log['intensity'],
                  log['intensity'] == null
                      ? Colors.white
                      : intensityColour(log['intensity']),
                ),
                ('Weight', log['progression'], Colors.white),
              ])
                WebCard.inset(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Label(label),
                      const SizedBox(height: 4),
                      Text(
                        '${value ?? '—'}',
                        style: tx(14, colour, weight: black),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (goal != null) ...[
            const SizedBox(height: 16),
            WebCard.inset(
              colour: goalColour(goal).withValues(alpha: .1),
              border: goalColour(goal).withValues(alpha: .3),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Label('Goal Progress'),
                  const SizedBox(height: 4),
                  Text('$goal', style: tx(14, goalColour(goal), weight: black)),
                ],
              ),
            ),
          ],
          if (parts(log).isNotEmpty) ...[
            const SizedBox(height: 16),
            const Label('Body Parts Trained'),
            const SizedBox(height: 8),
            BodyParts(log),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 16),
            WebCard.inset(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Label('Trainer Notes'),
                  const SizedBox(height: 4),
                  Text(
                    '"$notes"',
                    style: tx(14, Tw.gray300, italic: true, height: relaxed),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.logs);

  final List<Json> logs;

  @override
  Widget build(BuildContext context) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('🏋️ Session History', size: 12),
        const SizedBox(height: 4),
        for (final l in logs.take(6))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: WebCard.inset(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${l['workout_type'] ?? 'Session'}',
                              style: tx(14, Colors.white, weight: black),
                            ),
                            Label(
                              [
                                Fmt.date(rowTime(l)),
                                if (l['session_duration'] != null)
                                  '${l['session_duration']} min',
                              ].join(' · '),
                              weight: bold,
                              tracking: wider,
                            ),
                          ],
                        ),
                      ),
                      if (l['intensity'] != null)
                        Tag(
                          '${l['intensity']}',
                          colour: intensityColour(l['intensity']),
                          weight: black,
                          tracking: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                        ),
                    ],
                  ),
                  if (parts(l).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        parts(l).join(' · '),
                        style: tx(10, Tw.gray500, weight: bold),
                      ),
                    ),
                  if ('${l['notes'] ?? ''}'.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '"${l['notes']}"',
                        style: tx(12, Tw.gray400, italic: true),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
