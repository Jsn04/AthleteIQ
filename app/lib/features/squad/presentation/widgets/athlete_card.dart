import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/score_ring.dart';
import '../../../athlete/application/athlete_providers.dart';
import '../../../athlete/presentation/widgets/athlete_cards.dart';
import '../../../profile/presentation/widgets/athlete_avatar.dart';
import '../../application/squad_providers.dart';
import 'athlete_parts.dart';

/// One athlete in the coach's list: who, how ready, today's answers and
/// whether they are here. A tap opens everything else.
class AthleteCard extends ConsumerWidget {
  const AthleteCard(this.athlete, {super.key, this.onMore});

  final Json athlete;

  /// Opens what else can be done with this athlete.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = '${athlete['name'] ?? ''}';
    final checkin = ref.watch(checkinsProvider.select((c) => c[norm(name)]));
    final insight = ref.watch(insightProvider(name)).value;
    final risk = ref.watch(riskProvider(name)).value;
    final level = ref.watch(verdictProvider(name));
    final words = said(insight?['insight']);
    final ready = checkin == null ? null : readinessOf(insight);

    return AppCard(
      padding: const EdgeInsets.all(16),
      onTap: () {
        ScoreRing.opened.value = name;
        context.push(AppRoutes.athlete(name));
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PersonRow(
            athlete,
            sub: athlete['age'] == null ? null : 'Age ${athlete['age']}',
            // A raised risk is worth showing even before today's check-in.
            tag: RiskBadge(
              level,
              checkedIn:
                  checkin != null ||
                  const {'red', 'yellow'}.contains(Tw.riskKey(level)),
            ),
            end: ValueListenableBuilder(
              valueListenable: ScoreRing.opened,
              child: ScoreRing(
                name: name,
                value: ready,
                colour: Tw.riskFill(readyLevel(ready)),
                size: 56,
                stroke: 5,
                figure: 22,
                ink: Tw.ink,
              ),
              builder: (_, open, ring) =>
                  HeroMode(enabled: open == name, child: ring!),
            ),
          ),
          const SizedBox(height: 14),
          TodayAnswers(checkin, name: name),
          const SizedBox(height: 12),
          NoteSignals(checkin?['text_analysis']),
          if (words != null) ...[
            Text(
              words,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: tx(14, Tw.gray400, height: 1.5),
            ),
            const SizedBox(height: 12),
          ],
          if (risk?['deception_flag'] == true) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Tag(
                "Effort and energy don't match",
                colour: Tw.orange400,
                icon: Icons.warning_amber_rounded,
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(child: AttendanceRow(name)),
              if (onMore != null)
                IconButton(
                  tooltip: 'More for $name',
                  onPressed: onMore,
                  icon: Icon(Icons.more_vert_rounded, color: Tw.gray500),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A photo, a name and a line under it, with something at the end.
class PersonRow extends StatelessWidget {
  const PersonRow(this.athlete, {super.key, this.sub, this.tag, this.end});

  final Json athlete;
  final String? sub;
  final Widget? tag;
  final Widget? end;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AthleteAvatar(athlete, size: 48),
      const SizedBox(width: 13),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${athlete['name'] ?? ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tx(16, Tw.ink, weight: bold, height: 1.3),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ?tag,
                if (sub != null) Text(sub!, style: tx(13, Tw.gray500)),
              ],
            ),
          ],
        ),
      ),
      if (end != null) ...[const SizedBox(width: 12), end!],
    ],
  );
}
