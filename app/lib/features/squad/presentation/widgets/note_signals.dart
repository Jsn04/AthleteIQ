import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/format.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/ui_kit.dart';

/// What the model picked up in the athlete's own words.
///
/// Coach-facing only. An athlete who knows their note is being read stops
/// writing honestly, and the note is the only place the numbers can be
/// contradicted — so this never appears on an athlete's own screens.
class NoteSignals extends StatelessWidget {
  const NoteSignals({super.key, required this.analysis});

  final Map<String, dynamic>? analysis;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    if (a == null) return const SizedBox.shrink();

    final pills = <(String, Color, IconData)>[
      if (a['injury_flag'] == true && a['injury_detail'] != null)
        (
          a['injury_detail'].toString(),
          AppColors.danger,
          Icons.personal_injury_rounded,
        ),
      if (a['mental_load_flag'] == true && a['mental_load_detail'] != null)
        (
          a['mental_load_detail'].toString(),
          AppColors.warning,
          Icons.psychology_rounded,
        ),
      if (a['mismatch'] == true && a['mismatch_detail'] != null)
        (a['mismatch_detail'].toString(), Brand.amber, Icons.rule_rounded),
      // Only worth saying on its own when nothing more specific was found.
      if (a['sentiment'] == 'negative' &&
          a['injury_flag'] != true &&
          a['mental_load_flag'] != true)
        ('Negative tone', AppColors.danger, Icons.trending_down_rounded),
      if (a['motivation'] == 'low')
        ('Low motivation', AppColors.inkMuted, Icons.battery_1_bar_rounded),
    ];
    if (pills.isEmpty) return const SizedBox.shrink();

    final summary = (a['summary'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppSurface(
        radius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.format_quote_rounded,
                  size: 15,
                  color: AppColors.inkFaint,
                ),
                const SizedBox(width: 6),
                Text(
                  'From their note',
                  style: AppType.body(
                    15,
                    weight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (text, colour, icon) in pills)
                  SoftPill(label: text, color: colour, icon: icon),
              ],
            ),
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 11),
              Text(cleanAiText(summary), style: AppType.body(13)),
            ],
          ],
        ),
      ),
    );
  }
}
