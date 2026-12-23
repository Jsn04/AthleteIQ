import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/utils/format.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/web_kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart' show said;

/// After sending: the new readiness score, and each answer against last time.
class CheckInDone extends ConsumerWidget {
  const CheckInDone({
    super.key,
    required this.name,
    required this.form,
    required this.last,
    required this.queued,
    required this.tip,
    required this.coach,
  });

  final String name;
  final Map<String, int> form;
  final Map<String, dynamic>? last;

  /// Kept on the phone, because there was no way to reach the server.
  final bool queued;
  final String tip;
  final String coach;

  Versus _change(Metric m) {
    final before = last?[m.key];
    if (before is! num) return (text: 'First one', tone: Tone.same);
    final d = form[m.key]! - before.round();
    if (d == 0) return (text: 'Same', tone: Tone.same);
    return (
      text: '${d > 0 ? '+' : '−'}${d.abs()}',
      tone: (m.highIsBad ? d < 0 : d > 0) ? Tone.good : Tone.bad,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asked = queued ? null : ref.watch(insightProvider(name));
    // The score from before this check-in is not the answer to it.
    final waiting = asked?.isLoading ?? false;
    final insight = waiting ? null : asked?.value;
    final score = insight?['score'] as num?;

    return WebPage(
      children: [
        const Gap(24),
        Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Tw.emerald500.withValues(alpha: .15),
                shape: BoxShape.circle,
                border: Border.all(color: Tw.emerald500.withValues(alpha: .4)),
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 30,
                color: Tw.emerald400,
              ),
            ),
            const SizedBox(height: 16),
            RisingTitle(
              'Thanks, ${Fmt.firstName(name)}',
              style: tx(30, Colors.white, weight: black, tracking: tight),
            ),
            const SizedBox(height: 4),
            Text(
              queued
                  ? "You're offline, so your check-in is saved on this phone. It sends itself when you're back."
                  : 'Your check-in is saved and your $coach can see it.',
              textAlign: TextAlign.center,
              style: tx(14, Tw.gray400),
            ),
          ],
        ),
        const Gap(24),
        WebCard(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              WebRing(
                value: score,
                colour: Tw.riskFill('${insight?['risk'] ?? ''}'),
                size: 80,
                child: Figure(
                  score ?? '–',
                  style: tx(24, Colors.white, weight: black, height: 1),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your readiness',
                        style: tx(16, Colors.white, weight: black),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        waiting
                            ? "Working it out from your training and today's answers..."
                            : said(insight?['athlete_message']) ??
                                  (score != null
                                      ? 'Out of 100, from your training and check-ins.'
                                      : queued
                                      ? 'It will be on your dashboard once this has sent.'
                                      : 'It will be on your dashboard in a moment.'),
                        style: tx(14, Tw.gray300, height: relaxed),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Gap(16),
        WebCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Today',
                      style: tx(12, Tw.gray400, weight: bold),
                    ),
                  ),
                  if (last != null)
                    Text(
                      'Since your last check-in',
                      style: tx(12, Tw.gray400, weight: bold),
                    ),
                ],
              ),
              for (final m in Metric.all)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 36,
                        child: Text(
                          '${form[m.key]}',
                          style: tx(24, m.colour, weight: black),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.label,
                              style: tx(14, Colors.white, weight: bold),
                            ),
                            Text(
                              m.wordFor(form[m.key]!),
                              style: tx(12, Tw.gray400),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _change(m).text,
                        style: tx(14, _change(m).tone.colour, weight: black),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const Gap(16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Tw.blue500.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Tw.blue500.withValues(alpha: .2)),
          ),
          child: Text(tip, style: tx(14, Tw.gray200, height: relaxed)),
        ),
        const Gap(20),
        WebButton(
          'Go to my dashboard',
          onTap: () => goHome(context),
          fill: Tw.blue600,
          size: 16,
          weight: black,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ],
    );
  }
}
