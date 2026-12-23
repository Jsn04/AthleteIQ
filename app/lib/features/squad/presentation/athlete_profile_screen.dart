import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/squad_providers.dart';
import '../data/drill.dart';
import '../../../core/widgets/icon_tile.dart';
import 'widgets/note_signals.dart';

/// One athlete, as the coach needs to read them in the ninety seconds before
/// a session: the risk call and why, the week's numbers, and what they have
/// actually been doing.
class AthleteProfileScreen extends ConsumerWidget {
  const AthleteProfileScreen({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(athleteDetailProvider(name));
    final session = ref.watch(sessionProvider);

    return AppScaffold(
      header: AppHeader(
        title: name,
        eyebrow: session?.academyName,
        back: true,
        actions: [
          GlassIconButton(
            icon: Icons.forum_rounded,
            tooltip: 'Message',
            onTap: () => context.push(AppRoutes.thread(name)),
          ),
          GlassIconButton(
            icon: Icons.family_restroom_rounded,
            tooltip: 'Parent view',
            onTap: () => context.push('${AppRoutes.parent}?name=$name'),
          ),
        ],
      ),
      onRefresh: () async => ref.refresh(athleteDetailProvider(name).future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
        children: [
          detail.when(
            loading: () => const SkeletonList(rows: 4, height: 110),
            error: (e, _) => NoticeBox(
              message: '$e',
              onRetry: () => ref.invalidate(athleteDetailProvider(name)),
            ),
            data: (d) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FadeSlideIn(child: _RiskHero(detail: d)),
                const SizedBox(height: 14),
                FadeSlideIn(
                  index: 1,
                  child: NoteSignals(analysis: d.noteAnalysis),
                ),
                if (d.summary.isNotEmpty) ...[
                  const SectionTitle('Readiness'),
                  FadeSlideIn(
                    index: 1,
                    child: AppSurface(
                      child: Text(
                        cleanAiText(d.summary),
                        style: AppType.body(14, color: AppColors.ink),
                      ),
                    ),
                  ),
                ],
                const SectionTitle('Last week'),
                FadeSlideIn(
                  index: 2,
                  child: MetricHistoryPanel(rows: d.history),
                ),
                const SectionTitle('Training load'),
                FadeSlideIn(
                  index: 3,
                  child: AppSurface(child: LoadDial(ratio: d.acwr)),
                ),
                _Drills(name: name),
                if (d.injuries.isNotEmpty) ...[
                  const SectionTitle('Injury log'),
                  for (final inj in d.injuries.take(5))
                    FadeSlideIn(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: AppSurface(
                          radius: 16,
                          shadow: false,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              IconTile(
                                icon: Icons.healing_rounded,
                                tint: AppColors.danger,
                                size: 32,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  '${inj['body_part'] ?? 'Injury'} · '
                                  '${inj['severity'] ?? '—'}',
                                  style: AppType.body(
                                    13.5,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                              Text(
                                Fmt.date(inj['created_at'] ?? inj['date']),
                                style: AppType.eyebrow(size: 10),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                const SectionTitle('Recent sessions'),
                if (d.logs.isEmpty)
                  AppSurface(
                    child: Text(
                      'No sessions logged yet. Log one from the Log tab and '
                      'the load numbers start working.',
                      style: AppType.body(13),
                    ),
                  )
                else
                  for (final log in d.logs.take(8))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: AppSurface(
                        radius: 16,
                        shadow: false,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${log['duration'] ?? '—'} min · '
                                    '${log['intensity'] ?? '—'}',
                                    style: AppType.body(
                                      13.5,
                                      weight: FontWeight.w600,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  if ((log['coach_notes'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Text(
                                      log['coach_notes'].toString(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppType.body(12),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              Fmt.ago(log['created_at'] ?? log['date']),
                              style: AppType.eyebrow(size: 10),
                            ),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 22),
                GhostButton(
                  label: 'Open weekly report',
                  icon: Icons.summarize_rounded,
                  onTap: () => context.push(AppRoutes.report(name)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskHero extends StatelessWidget {
  const _RiskHero({required this.detail});

  final AthleteDetail detail;

  @override
  Widget build(BuildContext context) {
    final colour = AppColors.forRisk(detail.riskLevel);
    return AppSurface(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      borderColor: colour.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Two different measures, side by side and labelled. They used
          // to sit apart with a bare "0" under one of them, so a coach
          // read an amber 51 next to a grey 0 and could not tell whether
          // the athlete was fine.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Readiness',
                      style: AppType.body(
                        15,
                        weight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        AnimatedCount(
                          value: detail.readiness ?? 0,
                          builder: (context, v) => Text(
                            detail.readiness == null ? '—' : '${v.round()}',
                            style: AppType.numeral(36, color: AppColors.ink),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: StatusText(
                            label: bandFor(detail.readiness),
                            color: AppColors.forScore(detail.readiness),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Injury risk',
                      style: AppType.body(
                        15,
                        weight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        // A missing score is a dash, not a zero. Zero is a
                        // real and very good result, and printing it when
                        // nothing was computed says the opposite.
                        AnimatedCount(
                          value: detail.riskScore ?? 0,
                          builder: (context, v) => Text(
                            detail.riskScore == null ? '—' : '${v.round()}',
                            style: AppType.numeral(36, color: AppColors.ink),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: StatusText(
                            label: detail.riskScore == null
                                ? 'Not enough data yet'
                                : AppColors.riskWord(detail.riskLevel),
                            color: colour,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ReadinessRing(score: detail.readiness, size: 92, stroke: 8),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            detail.verdict.isNotEmpty
                ? cleanAiText(detail.verdict)
                : verdictFor(detail.readiness),
            style: AppType.body(14, color: AppColors.ink),
          ),
          if (detail.deceptionFlag) ...[
            const SizedBox(height: 14),
            NoticeBox(
              icon: Icons.flag_rounded,
              color: AppColors.warning,
              message:
                  'Their answers do not line up with their training load. '
                  'Worth a conversation, not a conclusion.',
            ),
          ],
          if (detail.signals.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'What drove this',
              style: AppType.body(
                15,
                weight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            for (final s in detail.signals.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: colour,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(cleanAiText(s), style: AppType.body(13)),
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

class _Drills extends ConsumerWidget {
  const _Drills({required this.name});

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drills = ref.watch(drillsProvider(name));
    return drills.maybeWhen(
      data: (list) => list.isEmpty
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle('Suggested work'),
                AppSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Divider(
                              height: 1,
                              color: AppColors.hairline,
                            ),
                          ),
                        _DrillRow(drill: list[i]),
                      ],
                    ],
                  ),
                ),
              ],
            ),
      orElse: () => const SizedBox.shrink(),
    );
  }
}

/// One suggested drill: what it is, how long, and why this athlete.
class _DrillRow extends StatelessWidget {
  const _DrillRow({required this.drill});

  final Drill drill;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              cleanAiText(drill.name),
              style: AppType.body(
                14,
                weight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ),
          if (drill.duration.isNotEmpty) ...[
            const SizedBox(width: 10),
            Text(
              drillDuration(drill.duration),
              style: AppType.body(12.5, color: AppColors.inkMuted),
            ),
          ],
        ],
      ),
      if (drill.category.isNotEmpty || drill.intensity.isNotEmpty) ...[
        const SizedBox(height: 7),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (drill.category.isNotEmpty)
              SoftPill(label: drill.category, color: AppColors.primaryDark),
            if (drill.intensity.isNotEmpty)
              SoftPill(label: drill.intensity, color: AppColors.inkMuted),
          ],
        ),
      ],
      if (drill.reason.isNotEmpty) ...[
        const SizedBox(height: 7),
        Text(cleanAiText(drill.reason), style: AppType.body(12.5)),
      ],
    ],
  );
}
