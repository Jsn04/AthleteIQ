import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../checkin/presentation/widgets/metric_slider_card.dart';
import '../application/athlete_providers.dart';

/// Everything an athlete can see about themselves on the website, as a
/// profile rather than a dashboard: who they are, where they stand today,
/// then plain lists for the numbers, the week, and any injuries.
class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final status = ref.watch(myStatusProvider);
    final injuries = ref.watch(myInjuriesProvider).value ?? const [];
    final name = session?.athleteName ?? '';

    return AppScaffold(
      header: const AppHeader(title: 'Profile', back: true),
      onRefresh: () async {
        ref.invalidate(myInjuriesProvider);
        ref.invalidate(myStatusProvider);
        await ref.read(myStatusProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          _Identity(
            name: name,
            sport: session?.sport ?? '',
            academy: session?.academyName ?? '',
          ),
          const SizedBox(height: 22),
          status.when(
            loading: () => const SkeletonList(rows: 4, height: 90),
            error: (e, _) => NoticeBox(
              message: '$e',
              onRetry: () => ref.invalidate(myStatusProvider),
            ),
            data: (me) => _Body(
              me: me,
              injuries: injuries,
              isGym: session?.isGym ?? false,
            ),
          ),
          GroupedSection(
            title: 'Account',
            indent: 16,
            footer: 'Logging out takes you back to who is using this phone.',
            children: [
              ListRow(
                title: 'Log out',
                destructive: true,
                onTap: () async {
                  final sure = await confirm(
                    context,
                    title: 'Log out?',
                    message: 'You will need your password to come back.',
                    confirmLabel: 'Log out',
                    destructive: true,
                  );
                  if (!sure) return;
                  await ref.read(sessionProvider.notifier).clearRole();
                  if (context.mounted) context.go(AppRoutes.role);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({
    required this.name,
    required this.sport,
    required this.academy,
  });

  final String name;
  final String sport;
  final String academy;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppAvatar(name: name, size: 64),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.body(
                22,
                weight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              [sport, academy].where((e) => e.isNotEmpty).join(' · '),
              style: AppType.body(13.5, color: AppColors.inkMuted),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Body extends StatelessWidget {
  const _Body({required this.me, required this.injuries, required this.isGym});

  final MyStatus me;
  final List<Map<String, dynamic>> injuries;
  final bool isGym;

  static const _risk = {
    'green': ('Low risk', Color(0xFF34D399)),
    'yellow': ('Medium risk', Color(0xFFFBBF24)),
    'red': ('High risk', Color(0xFFFB7185)),
  };

  String get _level => (me.insights['risk'] ?? me.riskLevel).toString();

  @override
  Widget build(BuildContext context) {
    final week = me.history.take(7).toList();
    double? avg(String key) {
      final v = [
        for (final r in week)
          if (r[key] is num) (r[key] as num).toDouble(),
      ];
      return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
    }

    final score = me.readiness;
    final riskScore = (me.risk['injury_risk_score'] as num?)?.round();
    final acwr = me.acwr;
    final tier = (me.risk['metrics'] is Map)
        ? (me.risk['metrics']['risk_tier'] ?? '').toString()
        : '';
    final verdict = Fmt.prose(me.risk['verdict']);
    final message = Fmt.prose(me.insights['athlete_message']);
    final insight = Fmt.prose(me.insights['insight']);
    final risk = _risk[_level];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Where they stand today.
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ReadinessRing(score: score, size: 92, stroke: 8, label: 'Ready'),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Today's status",
                    style: AppType.body(13, color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: 6),
                  if (risk != null)
                    SoftPill(label: risk.$1, color: risk.$2, dot: true),
                  if (tier.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Workload: $tier'
                      '${acwr != null && acwr > 0 ? ' · ACWR ${acwr.toStringAsFixed(2)}' : ''}',
                      style: AppType.body(13, color: AppColors.inkMuted),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (message.isNotEmpty && message != 'No data yet') ...[
          const SizedBox(height: 16),
          _Quote(
            label: isGym ? 'Your trainer says' : 'Your coach says',
            text: message,
          ),
        ],
        const SizedBox(height: 24),

        GroupedSection(
          title: 'Your numbers',
          indent: 16,
          footer:
              'ACWR compares your last 7 days of training with your 28-day '
              'average, to flag sudden spikes.',
          children: [
            _NumberRow(
              label: 'Avg readiness',
              value: score == null ? '—' : '$score/100',
              colour: AppColors.forScore(score),
            ),
            _NumberRow(
              label: 'Injury risk',
              value: riskScore == null ? '—' : '$riskScore/100',
              colour: risk?.$2 ?? AppColors.inkMuted,
            ),
            _NumberRow(
              label: 'ACWR',
              value: acwr != null && acwr > 0 ? acwr.toStringAsFixed(2) : '—',
              colour: _acwrColour(acwr),
              note: acwr == null || acwr == 0
                  ? 'Building baseline. Needs sessions from earlier weeks.'
                  : _acwrWord(acwr),
            ),
            _NumberRow(
              label: 'Active days',
              value: '${week.length}',
              colour: AppColors.ink,
            ),
          ],
        ),

        GroupedSection(
          title: '7-day averages',
          indent: 16,
          children: [
            for (final m in Metric.all)
              _NumberRow(
                label: m.label,
                value: avg(m.key)?.toStringAsFixed(1) ?? '—',
                colour: kCheckinColours[m.key] ?? m.colour,
              ),
          ],
        ),

        const SectionTitle('Recovery insight'),
        _TextCard(
          text: insight.isEmpty || insight == 'No data yet'
              ? 'Gathering wellness patterns…'
              : '"$insight"',
          italic: insight.isNotEmpty && insight != 'No data yet',
        ),
        const SizedBox(height: 22),

        const SectionTitle('Injury prediction'),
        _Prediction(
          level: risk?.$1,
          colour: risk?.$2 ?? AppColors.inkMuted,
          score: riskScore,
          verdict: verdict,
          analysing: me.risk.isEmpty,
        ),
        const SizedBox(height: 22),

        const SectionTitle('Weekly trend'),
        MetricHistoryPanel(rows: me.history),
        const SizedBox(height: 22),

        GroupedSection(
          title: 'Recent check-ins',
          indent: 16,
          children: [
            if (me.history.where((r) => r['energy'] != null).isEmpty)
              const ListRow(
                title: 'No check-ins yet',
                value: 'Your first one shows up here.',
              )
            else
              for (final r
                  in me.history.where((r) => r['energy'] != null).take(7))
                _CheckinRow(row: r),
          ],
        ),

        GroupedSection(
          title: 'Injury history',
          indent: 16,
          children: [
            if (injuries.isEmpty)
              const ListRow(
                title: 'No injuries logged',
                value: 'Nothing on record.',
              )
            else
              for (final i in injuries) _InjuryRow(injury: i),
          ],
        ),
      ],
    );
  }

  static Color _acwrColour(double? v) {
    if (v == null || v == 0) return const Color(0xFF60A5FA);
    if (v > 1.5) return const Color(0xFFFB7185);
    if (v > 1.3 || v < 0.8) return const Color(0xFFFBBF24);
    return const Color(0xFF34D399);
  }

  static String _acwrWord(double v) {
    if (v > 1.5) return 'High risk';
    if (v > 1.3) return 'Caution';
    if (v < 0.8) return 'Undertraining';
    return 'Optimal';
  }
}

class _NumberRow extends StatelessWidget {
  const _NumberRow({
    required this.label,
    required this.value,
    required this.colour,
    this.note,
  });

  final String label;
  final String value;
  final Color colour;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppType.body(
                  15,
                  weight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              if (note != null) ...[
                const SizedBox(height: 2),
                Text(
                  note!,
                  style: AppType.body(12.5, color: AppColors.inkMuted),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: AppType.body(20, weight: FontWeight.w800, color: colour),
        ),
      ],
    ),
  );
}

class _Quote extends StatelessWidget {
  const _Quote({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.outline),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppType.body(
              12.5,
              weight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '"$text"',
            style: AppType.body(
              14,
              color: AppColors.ink,
            ).copyWith(fontStyle: FontStyle.italic, height: 1.45),
          ),
        ],
      ),
    ),
  );
}

class _TextCard extends StatelessWidget {
  const _TextCard({required this.text, this.italic = false});

  final String text;
  final bool italic;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: AppSurface(
      child: Text(
        text,
        style:
            AppType.body(
              14,
              color: italic ? AppColors.ink : AppColors.inkMuted,
            ).copyWith(
              fontStyle: italic ? FontStyle.italic : FontStyle.normal,
              height: 1.5,
            ),
      ),
    ),
  );
}

class _Prediction extends StatelessWidget {
  const _Prediction({
    required this.level,
    required this.colour,
    required this.score,
    required this.verdict,
    required this.analysing,
  });

  final String? level;
  final Color colour;
  final int? score;
  final String verdict;
  final bool analysing;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: AppSurface(
      child: analysing
          ? Text(
              'Analysing training load…',
              style: AppType.body(14, color: AppColors.inkMuted),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        level ?? '—',
                        style: AppType.body(
                          22,
                          weight: FontWeight.w800,
                          color: colour,
                        ),
                      ),
                    ),
                    if (score != null)
                      Text(
                        'Score $score/100',
                        style: AppType.body(13, color: AppColors.inkMuted),
                      ),
                  ],
                ),
                if (score != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (score! / 100).clamp(0, 1),
                      minHeight: 6,
                      color: colour,
                      backgroundColor: AppColors.field,
                    ),
                  ),
                ],
                if (verdict.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    verdict,
                    style: AppType.body(
                      13.5,
                      color: AppColors.inkMuted,
                    ).copyWith(height: 1.5),
                  ),
                ],
              ],
            ),
    ),
  );
}

class _CheckinRow extends StatelessWidget {
  const _CheckinRow({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            Fmt.date(row['created_at'] ?? row['date']),
            style: AppType.body(13, color: AppColors.inkMuted),
          ),
        ),
        for (final m in Metric.all)
          Expanded(
            child: Column(
              children: [
                Text(
                  '${(row[m.key] as num?)?.round() ?? '—'}',
                  style: AppType.body(
                    18,
                    weight: FontWeight.w800,
                    color: kCheckinColours[m.key] ?? m.colour,
                  ),
                ),
                Text(
                  m.label.substring(0, 2),
                  style: AppType.body(11, color: AppColors.inkFaint),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _InjuryRow extends StatelessWidget {
  const _InjuryRow({required this.injury});

  final Map<String, dynamic> injury;

  static Color _severity(String s) => switch (s) {
    'severe' => const Color(0xFFFB7185),
    'moderate' => const Color(0xFFFBBF24),
    _ => const Color(0xFF34D399),
  };

  static Color _state(String s) => switch (s) {
    'active' => const Color(0xFFFB7185),
    'recovering' => const Color(0xFFFBBF24),
    _ => const Color(0xFF34D399),
  };

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    final severity = (injury['severity'] ?? '').toString().toLowerCase();
    final state = (injury['status'] ?? '').toString().toLowerCase();
    final type = (injury['injury_type'] ?? '').toString();
    final notes = (injury['notes'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  (injury['body_part'] ?? 'Injury').toString(),
                  style: AppType.body(
                    15,
                    weight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              if (severity.isNotEmpty)
                SoftPill(label: _cap(severity), color: _severity(severity)),
            ],
          ),
          if (type.isNotEmpty)
            Text(
              _cap(type),
              style: AppType.body(13, color: AppColors.inkMuted),
            ),
          const SizedBox(height: 4),
          Text(
            Fmt.fullDate(injury['date_occurred'] ?? injury['created_at']),
            style: AppType.body(12.5, color: AppColors.inkFaint),
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '"$notes"',
              style: AppType.body(
                13,
                color: AppColors.inkMuted,
              ).copyWith(fontStyle: FontStyle.italic),
            ),
          ],
          if (state.isNotEmpty) ...[
            const SizedBox(height: 8),
            SoftPill(label: _cap(state), color: _state(state), dot: true),
          ],
        ],
      ),
    );
  }
}
