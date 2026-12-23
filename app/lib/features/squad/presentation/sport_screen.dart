import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/ui/polling.dart';
import '../../../core/ui/kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../application/squad_providers.dart';
import 'widgets/athlete_card.dart';

/// Everybody in one sport.
class SportScreen extends ConsumerStatefulWidget {
  const SportScreen({super.key, required this.sport});

  final String sport;

  @override
  ConsumerState<SportScreen> createState() => _SportScreenState();
}

class _SportScreenState extends ConsumerState<SportScreen> with Polling {
  @override
  void poll() => ref.invalidate(rosterProvider);

  Future<void> _refresh() async {
    poll();
    refreshVerdicts(ref);
    await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final roster = ref.watch(rosterProvider);
    final checkins = ref.watch(checkinsProvider);
    final people = [
      for (final a in roster.value ?? const <Json>[])
        if (norm(a['sport']) == norm(widget.sport)) a,
    ];
    final levels = [
      for (final a in people) ref.watch(verdictProvider('${a['name']}')),
    ];
    final red = levels.where((l) => Tw.riskKey(l) == 'red').length;
    final yellow = levels.where((l) => Tw.riskKey(l) == 'yellow').length;
    return AppPage(
      title: widget.sport,
      sub: '${people.length} athlete${people.length == 1 ? '' : 's'}',
      lazy: true,
      onRefresh: _refresh,
      children: [
        if (!roster.hasValue)
          roster.hasError ? LoadFailed(onRetry: _refresh) : const PageSkeleton()
        else if (people.isEmpty)
          Empty(
            icon: Icons.groups_rounded,
            title: 'Nobody in ${widget.sport} yet',
            text: 'Athletes show up here once they are added with this sport.',
          )
        else ...[
          PairGrid(
            key: const ValueKey('counts'),
            children: [
              StatCard(
                label: 'Need rest',
                value: red,
                colour: red > 0 ? Tw.rose400 : null,
              ),
              StatCard(
                label: 'Keep an eye on',
                value: yellow,
                colour: yellow > 0 ? Tw.amber400 : null,
              ),
            ],
          ),
          const Gap(12),
          for (final a in people) ...[
            _Person(
              a,
              key: ValueKey(a['id']),
              here: checkins.containsKey(norm(a['name'])),
            ),
            const Gap(10),
          ],
        ],
      ],
    );
  }
}

class _Person extends ConsumerWidget {
  const _Person(this.athlete, {super.key, required this.here});

  final Json athlete;
  final bool here;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = '${athlete['name'] ?? ''}';
    final ready = here
        ? readinessOf(ref.watch(insightProvider(name)).value)
        : null;
    final level = ref.watch(verdictProvider(name));
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(AppRoutes.athlete(name)),
      child: PersonRow(
        athlete,
        sub: athlete['age'] == null ? null : 'Age ${athlete['age']}',
        tag: RiskBadge(level, checkedIn: here),
        end: Dial(
          value: ready,
          colour: Tw.riskFill(readyLevel(ready)),
          size: 52,
          stroke: 5,
          child: Text('${ready ?? '–'}', style: score(20, Tw.ink)),
        ),
      ),
    );
  }
}
