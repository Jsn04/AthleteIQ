import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/constants/metrics.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../checkin/application/checkin_providers.dart';
import '../application/athlete_providers.dart';

/// The athlete's own screen: today's readiness, what it is built on, and the
/// one thing to do next.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final status = ref.watch(myStatusProvider);
    final done = ref.watch(doneTodayProvider).value ?? false;

    return AppScaffold(
      header: AppHeader(
        title: Fmt.firstName(session?.athleteName ?? 'You'),
        eyebrow: Fmt.weekday(DateTime.now()),
        actions: [
          GlassIconButton(
            icon: Icons.person_outline_rounded,
            tooltip: 'Profile',
            onTap: () => context.push(AppRoutes.me),
          ),
          // Without this an athlete who tapped the wrong card on the role
          // screen has no way back to it.
          GlassIconButton(
            icon: Icons.tune_rounded,
            tooltip: 'Settings',
            onTap: () => context.push(AppRoutes.academy),
          ),
        ],
      ),
      onRefresh: () async {
        ref.invalidate(doneTodayProvider);
        ref.invalidate(myStatusProvider);
        await ref.read(myStatusProvider.future);
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, navInset(context)),
        children: [
          status.when(
            loading: () => const SkeletonList(rows: 4, height: 100),
            error: (e, _) => NoticeBox(
              message: '$e',
              onRetry: () => ref.invalidate(myStatusProvider),
            ),
            data: (me) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FadeSlideIn(
                  child: _ReadinessCard(me: me, done: done),
                ),
                const SizedBox(height: 12),
                if (!done)
                  FadeSlideIn(
                    index: 1,
                    child: PrimaryButton(
                      label: 'Check in for today',
                      onTap: () => context.push(AppRoutes.checkIn),
                    ),
                  ),
                if (me.summary.isNotEmpty) ...[
                  const SectionTitle('What your coach sees'),
                  FadeSlideIn(
                    index: 2,
                    child: AppSurface(
                      child: Text(
                        me.summary,
                        style: AppType.body(14, color: AppColors.ink),
                      ),
                    ),
                  ),
                ],
                const SectionTitle('Your last week'),
                FadeSlideIn(
                  index: 3,
                  child: MetricHistoryPanel(rows: me.history),
                ),
                const SectionTitle('Training load'),
                FadeSlideIn(
                  index: 4,
                  child: AppSurface(child: LoadDial(ratio: me.acwr)),
                ),
                const SizedBox(height: 18),
                FadeSlideIn(
                  index: 5,
                  child: Row(
                    children: [
                      Expanded(
                        child: _Shortcut(
                          icon: Icons.self_improvement_rounded,
                          label: 'MindLab',
                          note: 'Calm your mind first',
                          onTap: () => context.push(AppRoutes.meditation),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Shortcut(
                          icon: Icons.summarize_rounded,
                          label: 'Weekly report',
                          note: 'How the week went',
                          onTap: () => context.push(
                            AppRoutes.report(session?.athleteName ?? ''),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadinessCard extends StatelessWidget {
  const _ReadinessCard({required this.me, required this.done});

  final MyStatus me;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final learning = !me.baselineActive && me.daysIn < AppConfig.baselineDays;
    final today = me.today;

    return AppSurface(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      child: Column(
        children: [
          ReadinessRing(score: me.readiness, size: 148, label: 'Readiness'),
          const SizedBox(height: 16),
          Text(
            verdictFor(me.readiness),
            style: AppType.body(
              18,
              weight: FontWeight.w700,
              color: AppColors.forScore(me.readiness),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            done
                ? 'Based on how you answered this morning.'
                : 'Check in and this updates straight away.',
            textAlign: TextAlign.center,
            style: AppType.body(13),
          ),
          if (learning) ...[
            const SizedBox(height: 14),
            NoticeBox(
              icon: Icons.school_rounded,
              color: AppColors.primary,
              message:
                  'Still learning your normal — ${me.daysIn} of '
                  '${AppConfig.baselineDays} days in. The score gets sharper '
                  'as you keep answering.',
            ),
          ],
          if (today != null) ...[
            const SizedBox(height: 18),
            Divider(color: AppColors.hairline),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final m in Metric.all)
                  Column(
                    children: [
                      Icon(m.icon, size: 16, color: m.colour),
                      const SizedBox(height: 6),
                      Text(
                        '${today[m.key] ?? '—'}',
                        style: AppType.numeral(22, color: m.colour),
                      ),
                      Text(
                        m.label.toUpperCase(),
                        style: AppType.eyebrow(size: 9),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.label,
    required this.note,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppSurface(
    onTap: onTap,
    padding: const EdgeInsets.all(15),
    radius: 18,
    shadow: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 21, color: AppColors.primaryDark),
        const SizedBox(height: 12),
        Text(label.toUpperCase(), style: AppType.display(17)),
        const SizedBox(height: 2),
        Text(note, style: AppType.body(11.5, height: 1.3)),
      ],
    ),
  );
}
