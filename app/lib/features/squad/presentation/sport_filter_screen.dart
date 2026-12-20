import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../application/squad_providers.dart';
import '../data/squad_member.dart';
import 'widgets/squad_tile.dart';
import '../../../core/constants/sport_style.dart';
import '../../../core/widgets/icon_tile.dart';

/// An academy that runs five sports is really five squads. This splits them
/// so a coach who only takes the swimmers is not reading past the footballers.
class SportFilterScreen extends ConsumerStatefulWidget {
  const SportFilterScreen({super.key, this.initial});

  final String? initial;

  @override
  ConsumerState<SportFilterScreen> createState() => _SportFilterScreenState();
}

class _SportFilterScreenState extends ConsumerState<SportFilterScreen> {
  String? _sport;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _sport = (i == null || i == 'all') ? null : i;
  }

  @override
  Widget build(BuildContext context) {
    final sports = ref.watch(sportsProvider);
    final all = ref.watch(squadProvider).value ?? const <SquadMember>[];
    final list = _sport == null
        ? all
        : all.where((m) => m.sport == _sport).toList();

    int avg(List<SquadMember> ms) {
      final scored = ms.where((m) => m.readiness != null).toList();
      if (scored.isEmpty) return 0;
      return (scored.fold<int>(0, (s, m) => s + m.readiness!) / scored.length)
          .round();
    }

    return AppScaffold(
      header: const AppHeader(title: 'By sport', eyebrow: 'Filter', back: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
        children: [
          if (sports.isEmpty)
            const EmptyState(
              icon: Icons.sports_rounded,
              title: 'No sports set',
              message: 'Give each athlete a sport and they group here.',
            )
          else ...[
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: sports.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final value = i == 0 ? null : sports[i - 1];
                  final selected = value == _sport;
                  final style = styleForSport(value);
                  return ChoiceChip(
                    avatar: Icon(
                      value == null ? Icons.groups_rounded : style.icon,
                      size: 16,
                      color: selected ? Colors.white : style.tint,
                    ),
                    label: Text(value ?? 'All'),
                    selected: selected,
                    onSelected: (_) => setState(() => _sport = value),
                  );
                },
              ),
            ),
            const SizedBox(height: 18),
            AppSurface(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (_sport != null) ...[
                              SportChip(sport: _sport, compact: true, size: 26),
                              const SizedBox(width: 9),
                            ],
                            Flexible(
                              child: Text(
                                (_sport ?? 'Whole squad').toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.display(22),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${list.length} athletes',
                          style: AppType.body(13),
                        ),
                      ],
                    ),
                  ),
                  ReadinessRing(
                    score: avg(list) == 0 ? null : avg(list),
                    size: 86,
                    stroke: 8,
                  ),
                ],
              ),
            ),
            const SectionTitle('Athletes'),
            for (var i = 0; i < list.length; i++)
              FadeSlideIn(
                index: i,
                child: SquadTile(
                  member: list[i],
                  onTap: () => context.push(AppRoutes.athlete(list[i].name)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
