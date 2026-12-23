import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/kit.dart';
import '../../application/athlete_providers.dart';

class _Exercise {
  const _Exercise(
    this.id,
    this.name,
    this.icon,
    this.colour,
    this.minutes,
    this.why,
  );

  final String id, name, why;
  final IconData icon;
  final int minutes;
  final Color colour;

  /// How well it suits the last check-in.
  double suits(Json? c) {
    double at(String key) => (c?[key] as num? ?? 5).toDouble();
    final mood = 10 - at('mood'), energy = 10 - at('energy');
    return switch (id) {
      'box' => energy * 1.5 + mood * .5,
      '478' => (10 - at('sleep')) * 2 + mood * .5,
      'sigh' => at('soreness') + mood * .5,
      'bodyscan' => at('soreness') * 1.5 + energy * .5,
      _ => mood * 1.5 + energy * .5,
    };
  }
}

const _all = [
  _Exercise(
    'box',
    'Box breathing',
    Icons.crop_square_rounded,
    Tw.indigo500,
    5,
    'Steadies them when energy is low or a big session is coming.',
  ),
  _Exercise(
    '478',
    '4-7-8 breathing',
    Icons.bedtime_outlined,
    Tw.purple500,
    4,
    'Helps the body wind down after a poor night.',
  ),
  _Exercise(
    'sigh',
    'Physiological sigh',
    Icons.air_rounded,
    Tw.sky500,
    2,
    'A quick reset when they are tense or sore.',
  ),
  _Exercise(
    'bodyscan',
    'Body scan',
    Icons.accessibility_new_rounded,
    Tw.emerald500,
    10,
    'Lets go of the tightness training leaves behind.',
  ),
  _Exercise(
    'visualise',
    'Visualisation',
    Icons.emoji_events_outlined,
    Tw.amber500,
    12,
    'Running through a good performance lifts a low mood.',
  ),
];

/// Two exercises for the mind, picked from the child's last check-in.
class MentalRechargeCard extends StatelessWidget {
  const MentalRechargeCard({
    super.key,
    required this.latest,
    required this.onOpen,
  });

  final Json? latest;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = latest;
    final best = _all.indexed.toList();
    if (c != null) {
      best.sort((a, b) {
        final by = b.$2.suits(c).compareTo(a.$2.suits(c));
        return by != 0 ? by : a.$1.compareTo(b.$1);
      });
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Label(
            'Calm the mind tonight',
            size: 12,
            icon: Icons.self_improvement_rounded,
          ),
          const SizedBox(height: 8),
          Text(
            c == null
                ? 'Two good ones to start with.'
                : 'Picked from their last check-in.',
            style: tx(14.5, Tw.gray400, height: 1.5),
          ),
          for (final (_, e) in best.take(2))
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: e.colour.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(e.icon, size: 22, color: e.colour),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.name,
                          style: tx(15, Tw.ink, weight: semibold, height: 1.3),
                        ),
                        const SizedBox(height: 2),
                        Text(e.why, style: tx(13, Tw.gray500, height: 1.4)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('${e.minutes} min', style: tx(13, Tw.gray400)),
                ],
              ),
            ),
          const SizedBox(height: 18),
          AppButton(
            'Open MindLab',
            onTap: onOpen,
            fill: Tw.gray850,
            wide: true,
          ),
        ],
      ),
    );
  }
}
