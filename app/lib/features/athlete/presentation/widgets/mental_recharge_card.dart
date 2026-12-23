import 'package:material_ui/material_ui.dart';

import '../../../../core/web/web_kit.dart';
import '../../application/athlete_providers.dart';

class _Exercise {
  const _Exercise(
    this.id,
    this.name,
    this.tag,
    this.emoji,
    this.colour,
    this.duration,
    this.why,
    this.when,
  );

  final String id, name, tag, emoji, duration, why, when;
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
    'Box Breathing',
    'FOCUS',
    '⬛',
    Tw.indigo500,
    '~5 min',
    'Used by Navy SEALs — calms the nervous system and restores mental sharpness before performance.',
    'energy is low or before a big session',
  ),
  _Exercise(
    '478',
    '4-7-8 Breathing',
    'CALM',
    '🌙',
    Color(0xFF8B5CF6),
    '~4 min',
    "Dr. Andrew Weil's technique — reduces anxiety and helps the body wind down for better sleep.",
    'sleep quality is poor or mood is anxious',
  ),
  _Exercise(
    'sigh',
    'Physiological Sigh',
    'RESET',
    '💨',
    Color(0xFF06B6D4),
    '~2 min',
    'Stanford research — the fastest known method to reduce acute stress in real time.',
    'stress or soreness is high and a quick reset is needed',
  ),
  _Exercise(
    'bodyscan',
    'Body Scan',
    'RELEASE',
    '🧘',
    Tw.emerald500,
    '~10 min',
    'Sports psychology technique — releases physical tension held in muscles before or after training.',
    'soreness is high or the body feels tight',
  ),
  _Exercise(
    'visualise',
    'Pre-Competition Visualisation',
    'PERFORM',
    '🏆',
    Tw.amber500,
    '~12 min',
    'Used by Olympic athletes — mentally rehearsing perfect execution boosts confidence and readiness.',
    'mood is low or a competition is approaching',
  ),
];

/// Two breathing exercises picked from the child's last check-in.
class MentalRechargeCard extends StatefulWidget {
  const MentalRechargeCard({
    super.key,
    required this.latest,
    required this.onOpen,
  });

  final Json? latest;
  final VoidCallback onOpen;

  @override
  State<MentalRechargeCard> createState() => _MentalRechargeCardState();
}

class _MentalRechargeCardState extends State<MentalRechargeCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.latest;
    final best = c == null
        ? _all
        : (_all.indexed.toList()..sort((a, b) {
                final by = b.$2.suits(c).compareTo(a.$2.suits(c));
                return by != 0 ? by : a.$1.compareTo(b.$1);
              }))
              .map((e) => e.$2)
              .toList();
    final picked = best.take(2).toList();
    final rest = _all.where((e) => !picked.contains(e));
    TextSpan strong(Object? v) => TextSpan(
      text: '$v/10',
      style: tx(11, Colors.white, weight: black),
    );

    return WebCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('🧠 Mind & Mental Recharge'),
          const SizedBox(height: 4),
          Text(
            'Guided exercises to suggest tonight',
            style: tx(12, Tw.gray500),
          ),
          if (c == null)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Tag(
                'Showing defaults',
                colour: Tw.gray500,
                fill: Color(0x80374151),
                border: Color(0x4D4B5563),
                radius: 8,
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            )
          else
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Tw.indigo500.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Tw.indigo500.withValues(alpha: .15)),
              ),
              child: Text.rich(
                TextSpan(
                  text: "Based on today's check-in — mood ",
                  children: [
                    strong(c['mood']),
                    const TextSpan(text: ', sleep '),
                    strong(c['sleep']),
                    const TextSpan(text: ', soreness '),
                    strong(c['soreness']),
                  ],
                ),
                style: tx(11, Tw.indigo300, height: relaxed),
              ),
            ),
          const SizedBox(height: 4),
          for (final e in picked)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ExerciseBox(
                emoji: e.emoji,
                name: e.name,
                tag: e.tag,
                tagColour: e.colour,
                duration: e.duration,
                children: [
                  Text(e.why, style: tx(12, Tw.gray300, height: relaxed)),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      text: 'BEST WHEN: ',
                      style: tx(10, e.colour, weight: bold, tracking: widest),
                      children: [
                        TextSpan(text: e.when, style: tx(10, Tw.gray400)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Center(
            child: Semantics(
              container: true,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Label(
                    _open
                        ? '▲ Show fewer'
                        : '▼ View all ${_all.length} exercises',
                    size: 12,
                    weight: bold,
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Column(
                    children: [
                      for (final e in rest)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Tw.gray700.withValues(alpha: .2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Tw.gray600.withValues(alpha: .2),
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(e.emoji, style: tx(18, Colors.white)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 8,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          e.name,
                                          style: tx(
                                            14,
                                            Tw.gray300,
                                            weight: black,
                                          ),
                                        ),
                                        _tag(e.tag, e.colour),
                                      ],
                                    ),
                                    Text(e.when, style: tx(11, Tw.gray500)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                e.duration,
                                style: tx(10, Tw.gray500, weight: bold),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.only(top: 12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Tw.gray700)),
            ),
            child: Column(
              children: [
                Text(
                  "Ask your child to try one of these before bed or before tomorrow's session.",
                  textAlign: TextAlign.center,
                  style: tx(10, Tw.gray500, height: relaxed),
                ),
                const SizedBox(height: 12),
                WebButton(
                  '🧘 OPEN MEDITATION & BREATHING →',
                  onTap: widget.onOpen,
                  fill: Tw.indigo600,
                  weight: black,
                  tracking: .06,
                  wide: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _tag(String tag, Color colour) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
  decoration: BoxDecoration(
    color: colour.withValues(alpha: .13),
    borderRadius: BorderRadius.circular(6),
  ),
  child: Text(
    tag,
    style: tx(9, colour, weight: black, tracking: widest),
  ),
);

/// One exercise: its name, how long it takes, and why.
class ExerciseBox extends StatelessWidget {
  const ExerciseBox({
    super.key,
    required this.emoji,
    required this.name,
    required this.duration,
    required this.children,
    this.nameColour = Colors.white,
    this.tag,
    this.tagColour = Tw.gray400,
  });

  final String emoji, name, duration;
  final Color nameColour, tagColour;
  final String? tag;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Tw.gray700.withValues(alpha: .4),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Tw.gray600.withValues(alpha: .3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(emoji, style: tx(20, Colors.white, height: 1.2)),
            Text(name, style: tx(14, nameColour, weight: black)),
            if (tag != null) _tag(tag!, tagColour),
            if (duration.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Tw.gray600,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '⏱ $duration',
                  style: tx(12, Tw.gray300, weight: bold),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );
}
