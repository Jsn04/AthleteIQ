import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/utils/format.dart';
import '../../../core/ui/nav.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/ui/stage.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/data/plain_words.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart'
    show readinessOf, readyLevel, said;
import 'widgets/score_reveal.dart';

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

    final advice = said(insight?['athlete_advice']);
    return Scaffold(
      backgroundColor: Tw.gray900,
      body: SafeArea(
        child: RevealHost(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: DrawnTick(size: 60)),
                      const SizedBox(height: 12),
                      Text(
                        'Thanks, ${Fmt.firstName(name)}',
                        textAlign: TextAlign.center,
                        style: tx(
                          29,
                          Tw.ink,
                          weight: bold,
                          tracking: -.03,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        queued
                            ? "You're offline, so your check-in is saved on this phone. It sends itself when you're back."
                            : 'Your check-in is saved and your $coach can see it.',
                        textAlign: TextAlign.center,
                        style: tx(15, Tw.gray400, height: 1.5),
                      ),
                      const SizedBox(height: 18),
                      Reveal(child: _score(waiting, insight, advice)),
                      const SizedBox(height: 12),
                      Reveal(child: _today()),
                      const SizedBox(height: 12),
                      Reveal(
                        child: AppCard(
                          colour: Tw.indigo500.withValues(alpha: .1),
                          border: Colors.transparent,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.lightbulb_outline_rounded,
                                size: 20,
                                color: Tw.indigo400,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  advice ?? tip,
                                  style: tx(14.5, Tw.gray200, height: 1.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                child: AppButton(
                  'Done',
                  onTap: () => goHome(context),
                  fill: Tw.indigo600,
                  wide: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _score(bool waiting, Map<String, dynamic>? insight, String? advice) {
    final value = readinessOf(insight);
    final colour = Stage.risk(readyLevel(value));
    return Stage(
      light: colour,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      child: Column(
        children: [
          ScoreReveal(
            form: form,
            value: value,
            colour: colour,
            waiting: waiting,
          ),
          const SizedBox(height: 14),
          Semantics(
            liveRegion: true,
            child: Column(
              children: [
                Text(
                  'Ready to train',
                  textAlign: TextAlign.center,
                  style: tx(18, Colors.white, weight: bold, height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  waiting
                      ? "Working it out from your training and today's answers"
                      : value != null
                      // Without advice the message is an old slogan.
                      ? (advice == null
                                ? null
                                : said(insight?['athlete_message'])) ??
                            plainSummary(form)
                      : queued
                      ? 'You will see it once this has sent.'
                      : 'It will be on your Today page in a moment.',
                  textAlign: TextAlign.center,
                  style: tx(14.5, Stage.muted, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _today() => AppCard(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
    child: Column(
      children: [
        Row(
          children: [
            const Expanded(child: Label("Today's answers", size: 12)),
            if (last != null)
              Text('Against last time', style: tx(12.5, Tw.gray500)),
          ],
        ),
        const SizedBox(height: 6),
        for (final (i, m) in Metric.all.indexed) ...[
          if (i > 0) Divider(height: 1, color: Tw.gray700),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                MetricIcon(m),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.label, style: tx(15, Tw.ink, weight: semibold)),
                      Text(m.wordFor(form[m.key]!), style: tx(13, Tw.gray500)),
                    ],
                  ),
                ),
                Text(
                  _change(m).text,
                  style: tx(14, _change(m).tone.colour, weight: semibold),
                ),
                SizedBox(
                  width: 42,
                  child: Text(
                    '${form[m.key]}',
                    textAlign: TextAlign.right,
                    style: score(28, Tw.ink),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}
