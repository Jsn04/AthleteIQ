import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/web/web_kit.dart';
import '../../../athlete/application/athlete_providers.dart';
import '../../../athlete/presentation/widgets/athlete_cards.dart';
import '../../application/squad_providers.dart';
import 'athlete_parts.dart';

/// One athlete on the coach's dashboard. Everything about them today, and a
/// tap opens their page.
class AthleteCard extends ConsumerWidget {
  const AthleteCard(this.athlete, {super.key});

  final Json athlete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = '${athlete['name'] ?? ''}';
    final checkin = ref.watch(checkinsProvider.select((c) => c[norm(name)]));
    final insight = ref.watch(insightProvider(name)).value;
    final risk = ref.watch(riskProvider(name)).value;
    final level = ref.watch(verdictProvider(name));
    final danger = risk?['injury_risk_score'];
    final words = said(insight?['insight']);

    return WebCard(
      padding: const EdgeInsets.all(16),
      border: switch (level) {
        'red' => Tw.rose500.withValues(alpha: .3),
        'yellow' => Tw.amber500.withValues(alpha: .2),
        _ => Tw.gray700,
      },
      onTap: () => context.push(AppRoutes.athlete(name)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Initial(name),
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
                      '${athlete['sport'] ?? ''}${athlete['age'] == null ? '' : ' · Age ${athlete['age']}'}'
                          .toUpperCase(),
                      style: tx(12, Tw.gray500, weight: bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Row(
                children: [
                  if (insight?['score'] != null && checkin != null) ...[
                    _ReadyBox(insight!['score'], Tw.risk(level)),
                    const SizedBox(width: 8),
                  ],
                  RiskBadge(level, checkedIn: checkin != null),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (danger != null) ...[
            _InjuryPill(danger, risk?['risk_level'] as String?),
            const SizedBox(height: 16),
          ],
          TodayAnswers(checkin, name: name),
          const SizedBox(height: 16),
          NoteSignals(checkin?['text_analysis']),
          AttendanceRow(name),
          if (risk != null) ...[const SizedBox(height: 8), _load(risk)],
          if (insight != null) _trust(insight),
          if (words != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: WebCard.inset(
                colour: Tw.gray900.withValues(alpha: .8),
                border: Tw.gray700,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Label(
                      '🤖 AI Insight',
                      colour: Tw.blue400,
                      tracking: 0,
                    ),
                    const SizedBox(height: 8),
                    Text(words, style: tx(14, Tw.gray300, height: relaxed)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _load(Json risk) {
    final acwr = risk['acwr'] as num?;
    final has = (risk['metrics'] as Map?)?['has_acwr'] == true;
    final sessions = (risk['sessions_28d'] as num?) ?? 0;
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Label('ACWR', weight: bold),
        if (has && acwr != null && acwr > 0)
          Tag(
            '$acwr',
            colour: acwr > 1.5
                ? Tw.rose400
                : acwr > 1.3
                ? Tw.amber400
                : acwr < .8
                ? Tw.blue400
                : Tw.emerald400,
            fill: Tw.gray900,
            border: Tw.gray700,
            radius: 4,
            size: 12,
            tracking: 0,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          )
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShortBar(sessions / 12, width: 80),
              const SizedBox(width: 8),
              Text(
                '$sessions/12 sessions',
                style: tx(10, Tw.gray500, weight: bold),
              ),
            ],
          ),
        if (risk['deception_flag'] == true)
          Text(
            '⚠️ DECEPTION FLAGGED',
            style: tx(10, Tw.orange400, weight: bold),
          ),
      ],
    );
  }

  Widget _trust(Json insight) {
    final days = (insight['baseline_days'] as num?) ?? 0;
    final trust = insight['confidence'];
    final off = insight['deviations'];
    final hrv = off is Map ? off['hrv'] : null;
    final tags = [
      if (insight['baseline_active'] == true)
        SmallTag('Baseline Active (${days}d)', Tw.emerald400)
      else if (days > 0)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Baseline:', style: tx(10, Tw.gray500, weight: bold)),
            const SizedBox(width: 6),
            ShortBar(days / 14, width: 56),
            const SizedBox(width: 6),
            Text('$days/14d', style: tx(10, Tw.gray500, weight: bold)),
          ],
        ),
      if (trust is Map && trust['enough_data'] == true)
        SmallTag('Trust ${trust['score']}%', switch ((trust['score'] as num?) ??
            0) {
          >= 85 => Tw.emerald400,
          >= 70 => Tw.blue400,
          _ => Tw.amber400,
        }),
      if (hrv is Map)
        SmallTag(
          '❤️ ${(off as Map)['heart_rate'] is Map ? off['heart_rate']['value'] : '—'} BPM · HRV ${hrv['value']}ms',
          Tw.rose400,
        ),
    ];
    if (tags.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: tags,
      ),
    );
  }
}

class _ReadyBox extends StatelessWidget {
  const _ReadyBox(this.score, this.colour);

  final Object score;
  final Color colour;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Tw.gray900,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Tw.gray700),
    ),
    child: Column(
      children: [
        Figure(score, style: tx(20, colour, weight: black)),
        const Label('Ready', weight: bold, tracking: 0),
      ],
    ),
  );
}

class _InjuryPill extends StatelessWidget {
  const _InjuryPill(this.score, this.level);

  final Object score;
  final String? level;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Tw.riskFill(level).withValues(alpha: .1),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Tw.riskFill(level).withValues(alpha: .2)),
    ),
    child: Column(
      children: [
        Text('$score', style: tx(18, Tw.risk(level), weight: black)),
        const Label('Injury Risk', weight: bold, tracking: 0),
      ],
    ),
  );
}
