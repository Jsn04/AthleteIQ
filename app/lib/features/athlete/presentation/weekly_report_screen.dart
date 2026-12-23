import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/athlete_providers.dart';

/// The week in one page. The backend only writes this at the weekend — a
/// half-week summary would be stale by Thursday and read as fact — so from
/// Monday to Friday this screen says so plainly instead of inventing one.
class WeeklyReportScreen extends ConsumerWidget {
  const WeeklyReportScreen({super.key, this.name, this.embedded = true});

  /// Null means the signed-in athlete's own report.
  final String? name;
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final who = name ?? session?.athleteName ?? '';
    if (who.isEmpty) {
      return const AppScaffold(
        child: EmptyState(
          icon: Icons.summarize_outlined,
          title: 'No athlete selected',
          message: 'Open an athlete to see their weekly report.',
        ),
      );
    }

    final report = ref.watch(weeklyReportProvider(who));

    return AppScaffold(
      header: AppHeader(
        title: 'Weekly report',
        eyebrow: name == null ? 'Your week' : who,
        back: !embedded,
      ),
      onRefresh: () async => ref.refresh(weeklyReportProvider(who).future),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, embedded ? 128 : 36),
        children: [
          report.when(
            loading: () => const SkeletonList(rows: 4, height: 96),
            error: (e, _) => NoticeBox(
              message: '$e',
              onRetry: () => ref.invalidate(weeklyReportProvider(who)),
            ),
            data: (r) {
              if (r.isEmpty) {
                return const EmptyState(
                  icon: Icons.summarize_outlined,
                  title: 'Nothing yet',
                  message: 'Reports appear once there is a week to report on.',
                );
              }
              if (r['week_in_progress'] == true) {
                return _InProgress(report: r);
              }
              return _Report(report: r, name: who);
            },
          ),
        ],
      ),
    );
  }
}

class _InProgress extends StatelessWidget {
  const _InProgress({required this.report});

  final Map<String, dynamic> report;

  @override
  Widget build(BuildContext context) {
    final days = (report['days_remaining'] as num?)?.toInt() ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FadeSlideIn(
          child: AppSurface(
            padding: EdgeInsets.fromLTRB(18, 24, 18, navInset(context)),
            child: Column(
              children: [
                Icon(
                  Icons.hourglass_bottom_rounded,
                  size: 34,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(height: 14),
                Text(
                  'THE WEEK IS STILL RUNNING',
                  textAlign: TextAlign.center,
                  style: AppType.display(22),
                ),
                const SizedBox(height: 8),
                Text(
                  days <= 0
                      ? 'The report is written at the weekend.'
                      : 'The report is written at the weekend — $days '
                            '${days == 1 ? 'day' : 'days'} to go.',
                  textAlign: TextAlign.center,
                  style: AppType.body(13.5),
                ),
              ],
            ),
          ),
        ),
        const SectionTitle('So far this week'),
        Row(
          children: [
            Expanded(
              child: StatTile(
                value: '${report['checkins_so_far'] ?? 0}',
                label: 'Check-ins',
                color: AppColors.energy,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatTile(
                value: '${report['sessions_so_far'] ?? 0}',
                label: 'Sessions',
                color: AppColors.primaryDark,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Report extends ConsumerWidget {
  const _Report({required this.report, required this.name});

  final Map<String, dynamic> report;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avg = (report['avg_readiness'] as num?)?.round();
    final delta = (report['delta'] as num?)?.toDouble() ?? 0;
    final scores =
        (report['readiness_scores'] as List?)?.whereType<num>().toList() ??
        const <num>[];
    final steps =
        (report['next_steps'] as List?)?.map((e) => e.toString()).toList() ??
        const <String>[];
    final flags =
        (report['flag_descriptions'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final pdf = (report['pdf_url'] ?? '').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FadeSlideIn(
          // A stub rather than a card: this is the one screen an athlete is
          // likely to screenshot for a parent, so it is shaped like a thing
          // you hand over.
          child: TicketCard(
            top: Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 4),
              child: Column(
                children: [
                  Text(
                    '${Fmt.date(report['week_start'])} – '
                    '${Fmt.date(report['week_end'])}',
                    style: AppType.eyebrow(size: 11),
                  ),
                  const SizedBox(height: 16),
                  ReadinessRing(score: avg, size: 132, label: 'Average'),
                  const SizedBox(height: 14),
                  if (delta != 0)
                    SoftPill(
                      label:
                          '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)} '
                          'on last week',
                      color: delta > 0 ? AppColors.success : AppColors.warning,
                      icon: delta > 0
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                    ),
                  if ((report['verdict'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      report['verdict'].toString(),
                      textAlign: TextAlign.center,
                      style: AppType.body(14, color: AppColors.ink),
                    ),
                  ],
                  const SizedBox(height: 14),
                ],
              ),
            ),
            bottom: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              child: StatsRow(
                size: 26,
                stats: [
                  (
                    '${report['sessions_present'] ?? 0}',
                    'of ${report['sessions_total'] ?? 0} sessions',
                    AppColors.primaryDark,
                  ),
                  (
                    '${report['attendance_pct'] ?? 0}',
                    '% attendance',
                    AppColors.success,
                  ),
                  ('${scores.length}', 'check-ins', AppColors.ink),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (scores.length > 1) ...[
          const SectionTitle('Readiness through the week'),
          AppSurface(
            child: Sparkline(
              values: scores,
              height: 76,
              colour: AppColors.forScore(avg),
            ),
          ),
        ],
        const SectionTitle('Training load'),
        AppSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LoadDial(ratio: (report['acwr'] as num?)?.toDouble()),
              const SizedBox(height: 12),
              Text(
                'Acute ${report['acute_load'] ?? 0} · '
                'Chronic ${report['chronic_load'] ?? 0} · '
                '${report['acwr_risk_tier'] ?? '—'}',
                style: AppType.body(12.5),
              ),
            ],
          ),
        ),
        if ((report['trend_summary'] ?? '').toString().isNotEmpty) ...[
          const SectionTitle('What happened'),
          AppSurface(
            child: Text(
              report['trend_summary'].toString(),
              style: AppType.body(14, color: AppColors.ink),
            ),
          ),
        ],
        if (flags.isNotEmpty) ...[
          const SectionTitle('Worth watching'),
          for (final f in flags)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: NoticeBox(
                icon: Icons.flag_rounded,
                color: AppColors.warning,
                message: f,
              ),
            ),
        ],
        if (steps.isNotEmpty) ...[
          const SectionTitle('Next week'),
          AppSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final s in steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 15,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(s, style: AppType.body(13.5))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if ((report['coach_note'] ?? '').toString().isNotEmpty) ...[
          const SectionTitle("Coach's note"),
          AppSurface(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primary.withValues(alpha: 0.14), Brand.fill02],
            ),
            child: Text(
              report['coach_note'].toString(),
              style: AppType.body(14, color: AppColors.ink),
            ),
          ),
        ],
        if (pdf.isNotEmpty) ...[
          const SizedBox(height: 22),
          GhostButton(
            label: 'Open the PDF',
            icon: Icons.picture_as_pdf_rounded,
            onTap: () =>
                launchUrl(Uri.parse(pdf), mode: LaunchMode.externalApplication),
          ),
        ],
      ],
    );
  }
}
