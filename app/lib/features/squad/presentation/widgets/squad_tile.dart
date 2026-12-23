import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../data/squad_member.dart';

/// One athlete in the squad list.
///
/// A row, not a card. Twenty cards of the same size stacked down a page is
/// what made this screen look template-made; the list is now one container
/// with hairline dividers and these rows inside it.
///
/// The status is coloured in exactly one place, the arc around the avatar,
/// with a dot and a word beside the score to name it. The score itself
/// stays white: when a filter is on, a list where every number is the same
/// green tells the coach nothing they did not already know from the filter.
class SquadTile extends StatelessWidget {
  const SquadTile({
    super.key,
    required this.member,
    required this.onTap,
    this.showSport = true,
    this.divider = true,
  });

  final SquadMember member;
  final VoidCallback onTap;

  /// Whether the sport badge earns its place. In a single-sport academy
  /// every badge is the same, so it says nothing.
  final bool showSport;

  /// Off for the last row in a group, so the list does not end on a line.
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final status = AppColors.forScore(member.readiness);
    final band = bandFor(member.readiness);

    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: BoxDecoration(
          border: divider
              ? Border(bottom: BorderSide(color: AppColors.outline, width: 0.6))
              : null,
        ),
        child: Row(
          children: [
            AppAvatar(
              name: member.name,
              ring: member.scored && member.readiness != null ? status : null,
              dim: !member.scored || member.readiness == null,
              sport: showSport ? member.sport : null,
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          member.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.body(
                            15,
                            weight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      if (member.checkedInToday) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: AppColors.success,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    member.headline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Tabular so the digits sit in the same columns all the way
                // down and the list can be read as a column of numbers.
                Text(
                  member.readiness?.toString() ?? '—',
                  style: AppType.numeral(
                    23,
                    color: member.readiness == null
                        ? AppColors.inkFaint
                        : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: status,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      band,
                      style: AppType.body(11, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
