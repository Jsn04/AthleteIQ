import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui_kit.dart';
import '../application/gym_providers.dart';
import '../data/gym_session.dart';

/// Every session the gym's trainers have logged, newest first, filterable
/// by member. The website's /gym-training-log.
class TrainingLogScreen extends ConsumerStatefulWidget {
  const TrainingLogScreen({super.key});

  @override
  ConsumerState<TrainingLogScreen> createState() => _TrainingLogScreenState();
}

class _TrainingLogScreenState extends ConsumerState<TrainingLogScreen> {
  /// Empty means everyone.
  String _member = '';

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(gymSessionsProvider);

    return AppScaffold(
      header: const AppHeader(
        title: 'Training log',
        eyebrow: 'EVERY SESSION LOGGED',
        back: true,
      ),
      child: sessions.when(
        loading: () => const SkeletonRows(),
        error: (_, _) => ErrorState(
          title: 'Could not load the training log',
          onRetry: () async {
            ref.invalidate(gymSessionsProvider);
            await ref.read(gymSessionsProvider.future);
          },
        ),
        data: (all) {
          if (all.isEmpty) {
            return const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Nothing logged yet',
              message:
                  'Sessions a trainer logs from the floor show up here, '
                  'newest first.',
            );
          }

          final names = {for (final s in all) s.memberName}.toList()..sort();
          final shown = _member.isEmpty
              ? all
              : all.where((s) => s.memberName == _member).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _Filter(
                      label: 'Everyone',
                      on: _member.isEmpty,
                      onTap: () => setState(() => _member = ''),
                    ),
                    for (final name in names)
                      _Filter(
                        label: name,
                        on: _member == name,
                        onTap: () => setState(() => _member = name),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GroupedSection(
                children: [
                  for (var i = 0; i < shown.length; i++)
                    _SessionRow(
                      session: shown[i],
                      showName: _member.isEmpty,
                      divider: i != shown.length - 1,
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Filter extends StatelessWidget {
  const _Filter({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: on ? AppColors.primary.withValues(alpha: 0.15) : Brand.fill05,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: on
                ? AppColors.primary.withValues(alpha: 0.7)
                : AppColors.outline,
          ),
        ),
        child: Text(
          label,
          style: AppType.body(
            12.5,
            weight: FontWeight.w700,
            color: on ? AppColors.primaryDark : AppColors.inkMuted,
          ),
        ),
      ),
    ),
  );
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.session,
    required this.showName,
    required this.divider,
  });

  final GymSession session;
  final bool showName;
  final bool divider;

  /// Intensity and goal progress are the two a trainer scans for, so they
  /// are the two that get colour.
  Color _intensityColor() => switch (session.intensity) {
    'Intense' => AppColors.danger,
    'Light' => AppColors.success,
    _ => AppColors.warning,
  };

  Color _goalColor() => switch (session.goalProgress) {
    'On Track' => AppColors.success,
    'Needs Attention' => AppColors.warning,
    _ => AppColors.sky,
  };

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    showName
                        ? session.memberName
                        : (session.workoutType.isEmpty
                              ? 'Session'
                              : session.workoutType),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(
                      14.5,
                      weight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Text(
                  relativeDay(session.loggedAt),
                  style: AppType.body(12, color: AppColors.inkFaint),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              [
                if (session.muscleLabel.isNotEmpty) session.muscleLabel,
                if (showName && session.workoutType.isNotEmpty)
                  session.workoutType,
                if (session.durationMinutes != null)
                  '${session.durationMinutes} min',
              ].join(' · '),
              style: AppType.body(12.5, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (session.intensity.isNotEmpty)
                  SoftPill(label: session.intensity, color: _intensityColor()),
                if (session.progression.isNotEmpty)
                  SoftPill(label: session.progression),
                if (session.goalProgress.isNotEmpty)
                  SoftPill(label: session.goalProgress, color: _goalColor()),
              ],
            ),
            if (session.notes.isNotEmpty) ...[
              const SizedBox(height: 9),
              Text(
                session.notes,
                style: AppType.body(12.5, color: AppColors.inkMuted),
              ),
            ],
          ],
        ),
      ),
      if (divider) Divider(height: 1, color: AppColors.hairline),
    ],
  );
}
