import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/ui/kit.dart';
import '../application/performance_providers.dart';

/// On a coach's Home: how many are improving, and the way to the team page.
class TeamPerformanceCard extends ConsumerWidget {
  const TeamPerformanceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamPerformanceProvider).value?.team;
    int of(String group) => team?.where((t) => t.group == group).length ?? 0;
    final empty = team != null && team.every((t) => t.group == 'none');
    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => context.push(AppRoutes.performance),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Label(
                  'Performance management',
                  size: 14,
                  icon: Icons.trending_up_rounded,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Tw.gray600),
            ],
          ),
          const SizedBox(height: 12),
          if (empty)
            Text(
              'Write a short note when you log a session, and see who is improving.',
              style: tx(15, Tw.gray400, height: 1.45),
            )
          else
            Row(
              children: [
                for (final (label, group, colour) in [
                  ('Improving', 'improving', Tw.emerald400),
                  ('Steady', 'steady', Tw.indigo400),
                  ('Slipping', 'slipping', Tw.rose400),
                ])
                  Expanded(
                    child: Column(
                      children: [
                        Figure(
                          team == null ? '–' : of(group),
                          style: score(34, colour),
                        ),
                        Text(label, style: tx(13, Tw.gray400)),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
