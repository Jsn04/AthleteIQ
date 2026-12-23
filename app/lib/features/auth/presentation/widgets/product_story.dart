import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/web/public_kit.dart';
import '../../../../core/web/web_kit.dart';
import '../../../../core/widgets/motion.dart' show stillness;
import '../landing_screen.dart' show indigoButton, landingShimmer;

const _edge = Color(0x12FFFFFF); // white at 7%
const _panel = Color(0x05FFFFFF);
const _violet300 = Color(0xFFC4B5FD);

/// The rest of the front page: why AthleteIQ exists, what is in it and how
/// it works.
class ProductStory extends StatelessWidget {
  const ProductStory({super.key, required this.counts, required this.onStart});

  final ({int academies, int athletes})? counts;
  final VoidCallback onStart;

  static const _features = [
    (
      '✓',
      '30-second check-in',
      'Athletes rate energy, sleep, soreness and mood on four sliders, from any phone.',
      Tw.indigo300,
    ),
    (
      '◔',
      'One readiness score',
      'A single 0 to 100 number per athlete per day, with the reasons sitting beside it.',
      Tw.green400,
    ),
    (
      '↗',
      'Workload and ACWR',
      'Acute against chronic workload, so a sudden jump in training load shows up before it hurts.',
      Tw.blue300,
    ),
    (
      '!',
      'Injury risk signals',
      'Wellness, workload and recent history combine into a green, amber or red tier for each athlete.',
      Tw.amber300,
    ),
    (
      '♥',
      'Parent recovery reports',
      'Parents see a weekly recovery summary and get updates on WhatsApp, with no extra app.',
      _violet300,
    ),
    (
      '▤',
      'Session planner',
      'Draft a session from how the squad actually feels today, then edit it like any plan.',
      Tw.indigo300,
    ),
  ];

  static const _steps = [
    ('Create your academy', 'Two minutes. Add your sports and your squad.'),
    ('Athletes check in', 'Thirty seconds each, before training.'),
    (
      'You see who needs a word',
      'Readiness, workload and risk for the whole squad, sorted.',
    ),
  ];

  static const _sports = [
    'Skating',
    'Cricket',
    'Football',
    'Badminton',
    'Basketball',
    'Tennis',
    'Swimming',
    'Gymnastics',
    'Athletics',
    'Gym and fitness',
  ];

  Widget _over(String text) => Text(
    text.toUpperCase(),
    style: dm(11, Tw.indigo400, weight: bold, tracking: .25),
  );

  Widget _shimmer(String text) => ShimmerText(
    text,
    seconds: 3,
    colours: landingShimmer,
    style: bebas(48, Colors.white),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 96, 24, 96),
        child: Column(
          children: [
            Reveal(child: _over('Why it exists')),
            const SizedBox(height: 24),
            const _LitWords(
              'Most coaches hear about an injury after it happens. AthleteIQ turns thirty second check-ins into readiness scores and early warnings, so the conversation starts first.',
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Reveal(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _over('What you get'),
                  const SizedBox(height: 12),
                  Text('EVERYTHING A COACH', style: bebas(48, Colors.white)),
                  _shimmer('CHECKS BEFORE TRAINING.'),
                ],
              ),
            ),
            const SizedBox(height: 24),
            for (final (i, (icon, title, text, tint)) in _features.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Reveal(child: _feature(i, icon, title, text, tint)),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        child: _readiness(),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 96),
        child: Column(
          children: [
            Reveal(
              child: Column(
                children: [
                  _over('How it works'),
                  const SizedBox(height: 12),
                  Text(
                    'THREE STEPS. NO HARDWARE.',
                    textAlign: TextAlign.center,
                    style: bebas(48, Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final (i, (title, text)) in _steps.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: Reveal(child: _step(i + 1, title, text)),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 96),
        child: Column(
          children: [
            Reveal(
              child: Column(
                children: [
                  _over('Built for every sport'),
                  const SizedBox(height: 12),
                  Text.rich(
                    TextSpan(
                      text: 'ONE APP. FIFTEEN SPORTS',
                      children: [
                        TextSpan(text: '+', style: bebas(48, Tw.indigo400)),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    style: bebas(48, Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final s in _sports)
                  Reveal(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .03),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .08),
                        ),
                      ),
                      child: Text(
                        s,
                        style: dm(
                          14,
                          Tw.gray300,
                          weight: semibold,
                          height: 1.43,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
        child: _GrowOnScroll(child: _numbers()),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 128),
        child: Reveal(
          child: Column(
            children: [
              Text(
                'SET UP YOUR ACADEMY',
                textAlign: TextAlign.center,
                style: bebas(48, Colors.white),
              ),
              _shimmer('IN TWO MINUTES.'),
              const SizedBox(height: 20),
              Text(
                "Add your squad today, and tomorrow's check-ins are already waiting for you.",
                textAlign: TextAlign.center,
                style: dm(16, Tw.gray500, weight: FontWeight.w300),
              ),
              const SizedBox(height: 32),
              PublicButton(
                'CREATE YOUR ACADEMY →',
                onTap: onStart,
                gradient: indigoButton,
                weight: black,
                tracking: .1,
                radius: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 36,
                  vertical: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _feature(
    int i,
    String icon,
    String title,
    String text,
    Color tint,
  ) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _edge),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            OnSeen(
              duration: const Duration(milliseconds: 600),
              builder: (_, t, child) => Transform.scale(
                scale: Curves.easeOutBack.transform(t.clamp(0, 1)),
                child: child,
              ),
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Tw.indigo500.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Tw.indigo500.withValues(alpha: .2)),
                ),
                child: Text(icon, style: dm(18, tint, weight: black)),
              ),
            ),
            const Spacer(),
            Text(
              '0${i + 1}',
              style: bebas(18, Tw.indigo500.withValues(alpha: .5)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(title.toUpperCase(), style: bebas(24, Colors.white, height: 1.33)),
        const SizedBox(height: 8),
        Text(text, style: dm(14, Tw.gray500, height: 1.625)),
      ],
    ),
  );

  Widget _readiness() => Container(
    padding: const EdgeInsets.all(32),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _edge),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Reveal(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _over('The number that matters'),
              const SizedBox(height: 12),
              Text(
                'A CLEAR ANSWER FOR EVERY ATHLETE.',
                style: bebas(48, Colors.white),
              ),
              const SizedBox(height: 20),
              Text(
                'Green means train as planned. Amber means keep an eye on it. Red means talk to them first. Each score comes with the check-in answers and workload behind it, so you can see why.',
                style: dm(
                  16,
                  Tw.gray400,
                  weight: FontWeight.w300,
                  height: 1.625,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
        Reveal(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 320),
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: Tw.gray950.withValues(alpha: .6),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: .08)),
              ),
              child: Column(
                children: [
                  Text(
                    'SAMPLE ATHLETE',
                    style: dm(10, Tw.gray500, weight: bold, tracking: .2),
                  ),
                  const SizedBox(height: 20),
                  WebRing(
                    value: 72,
                    colour: Tw.green400,
                    size: 160,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Figure(72, style: bebas(52, Colors.white)),
                        Text(
                          'READINESS',
                          style: dm(
                            10,
                            Tw.gray500,
                            weight: bold,
                            tracking: .15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Tw.green400,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'LOW RISK',
                        style: dm(12, Tw.green400, weight: bold, tracking: .1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _step(int n, String title, String text) => Column(
    children: [
      Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Tw.gray950,
          shape: BoxShape.circle,
          border: Border.all(color: Tw.indigo500.withValues(alpha: .4)),
        ),
        child: Text('$n', style: bebas(24, Tw.indigo300, tracking: 0)),
      ),
      const SizedBox(height: 20),
      Text(
        title.toUpperCase(),
        textAlign: TextAlign.center,
        style: bebas(24, Colors.white, height: 1.33),
      ),
      const SizedBox(height: 4),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 256),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: dm(14, Tw.gray500, height: 1.625),
        ),
      ),
    ],
  );

  Widget _numbers() => Reveal(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Tw.indigo600, Tw.indigo600, Color(0xFF7C3AED)],
        ),
        boxShadow: [
          BoxShadow(
            color: Tw.indigo500.withValues(alpha: .45),
            blurRadius: 60,
            spreadRadius: -26,
            offset: const Offset(0, 30),
          ),
        ],
      ),
      child: PairGrid(
        gap: 24,
        children: [
          if (counts case final c?) ...[
            _number(
              c.academies,
              c.academies == 1 ? 'Academy live' : 'Academies live',
            ),
            if (c.athletes > 0) _number(c.athletes, 'Athletes tracked'),
          ],
          _number('30 SEC', 'Per check-in'),
          _number('15+', 'Sports'),
        ],
      ),
    ),
  );

  Widget _number(Object value, String label) => Column(
    children: [
      FittedBox(
        child: Figure(value, style: bebas(60, Colors.white, tracking: 0)),
      ),
      const SizedBox(height: 8),
      Text(
        label.toUpperCase(),
        textAlign: TextAlign.center,
        style: dm(
          12,
          const Color(0xCCE0E7FF),
          weight: bold,
          tracking: .2,
          height: 1.33,
        ),
      ),
    ],
  );
}

/// How far a widget has come up the screen, 0 at the bottom edge and 1 by
/// the time it is [to] of the way up.
double _risen(BuildContext context, double to) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return 0;
  final h = MediaQuery.sizeOf(context).height;
  final top = box.localToGlobal(Offset.zero).dy;
  return ((h - top) / (h * to)).clamp(0, 1);
}

/// A sentence whose words light up as it is scrolled through.
class _LitWords extends StatelessWidget {
  const _LitWords(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final words = text.toUpperCase().split(' ');
    final scroll = Scrollable.maybeOf(context)?.position;
    return AnimatedBuilder(
      animation: scroll ?? const AlwaysStoppedAnimation(0),
      builder: (context, _) {
        final t = stillness(context) ? 1.0 : _risen(context, .62);
        return Text.rich(
          TextSpan(
            children: [
              for (final (i, w) in words.indexed)
                TextSpan(
                  text: '$w ',
                  style: TextStyle(
                    color: const Color(0xFFEEF2FF).withValues(
                      alpha: math.max(
                        .16,
                        (t * (words.length + 4) - i).clamp(0, 1).toDouble(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          semanticsLabel: text,
          textAlign: TextAlign.center,
          style: bebas(
            36,
            const Color(0xFFEEF2FF),
            tracking: .025,
            height: 1.05,
          ),
        );
      },
    );
  }
}

class _GrowOnScroll extends StatelessWidget {
  const _GrowOnScroll({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation:
        Scrollable.maybeOf(context)?.position ??
        const AlwaysStoppedAnimation(0),
    child: child,
    builder: (context, child) => Transform.scale(
      scale: stillness(context) ? 1 : .88 + .12 * _risen(context, .5),
      child: child,
    ),
  );
}
