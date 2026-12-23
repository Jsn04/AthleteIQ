import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/ui/kit.dart';
import '../../../athlete/application/athlete_providers.dart';
import '../../../athlete/presentation/widgets/athlete_cards.dart';
import '../../../profile/presentation/widgets/athlete_avatar.dart';
import '../../application/squad_providers.dart';
import 'athlete_parts.dart';

/// One athlete on the coach's home: who, how ready, today's answers and
/// whether they are here. A tap opens everything else.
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
    final words = said(insight?['insight']);
    final ready = checkin == null ? null : insight?['score'] as num?;

    return AppCard(
      padding: const EdgeInsets.all(16),
      onTap: () => context.push(AppRoutes.athlete(name)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PersonRow(
            athlete,
            sub: athlete['age'] == null ? null : 'Age ${athlete['age']}',
            tag: RiskBadge(level, checkedIn: checkin != null),
            end: Dial(
              value: ready,
              colour: Tw.riskFill(level),
              size: 56,
              stroke: 5,
              child: Figure(ready ?? '–', style: score(22, Tw.ink)),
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
          AttendanceRow(name),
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
