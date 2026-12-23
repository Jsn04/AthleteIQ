import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/format.dart';
import '../../../core/utils/json.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../squad/application/squad_providers.dart';
import 'widgets/gym_parts.dart';

/// Every session the trainers have logged.
class TrainingLogScreen extends ConsumerStatefulWidget {
  const TrainingLogScreen({super.key});

  @override
  ConsumerState<TrainingLogScreen> createState() => _TrainingLogScreenState();
}

class _TrainingLogScreenState extends ConsumerState<TrainingLogScreen> {
  String? _only;

  Future<void> _refresh() async {
    ref
      ..invalidate(rosterProvider)
      ..invalidate(gymSessionsProvider);
    await ref.read(gymSessionsProvider.future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(gymSessionsProvider);
    final members = ref.watch(rosterProvider).value ?? const [];
    final all = sessions.value ?? const [];
    final shown = [
      for (final l in all)
        if (_only == null || norm(l['athlete_name']) == norm(_only)) l,
    ];

    Widget tab(String label, String? name) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Center(
        child: Choice(
          label,
          on: _only == name,
          onTap: () => setState(() => _only = name),
        ),
      ),
    );

    return AppPage(
      title: 'Training log',
      sub: '${all.length} session${all.length == 1 ? '' : 's'} so far',
      lazy: true,
      onRefresh: _refresh,
      children: [
        if (members.isNotEmpty) ...[
          SizedBox(
            key: const ValueKey('members'),
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              children: [
                tab('Everyone', null),
                for (final m in members)
                  tab(Fmt.firstName('${m['name']}'), '${m['name']}'),
              ],
            ),
          ),
          const Gap(16),
        ],
        if (!sessions.hasValue)
          sessions.hasError
              ? LoadFailed(onRetry: _refresh)
              : const PageSkeleton()
        else if (shown.isEmpty)
          const Empty(
            icon: Icons.fitness_center_rounded,
            title: 'No sessions here yet',
            text: 'Log one from the button in the middle of the bar, or from a member.',
          )
        else
          for (final (i, l) in shown.indexed) ...[
            AppCard(
              key: ValueKey('${l['id'] ?? i} ${l['created_at']}'),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Avatar('${l['athlete_name'] ?? ''}', size: 34),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          '${l['athlete_name'] ?? ''}',
                          style: tx(14.5, Tw.gray300, weight: semibold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SessionLine(l),
                ],
              ),
            ),
            const Gap(10),
          ],
      ],
    );
  }
}
