import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/constants/metrics.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../../core/widgets/motion.dart' show stillness;
import 'sign_in_screen.dart';

/// Night outside, whichever look the app is in.
const nightBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

/// The front door: the brand, a check-in turning into a score, and the two
/// ways in, always within reach of a thumb.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: nightBars,
    child: Scaffold(
      backgroundColor: Stage.page,
      body: Stack(
        children: [
          const Positioned.fill(
            child: Stage(
              radius: 0,
              padding: EdgeInsets.zero,
              centre: Offset(.5, .36),
              lanes: 7,
              child: SizedBox.expand(),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _hero()),
                      const SizedBox(height: 14),
                      _In(
                        at: 3,
                        child: AppButton(
                          'Sign in',
                          onTap: () => openSignIn(context),
                          fill: Tw.indigo600,
                          wide: true,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _In(
                        at: 4,
                        child: AppButton(
                          'Set up a new academy',
                          onTap: () => openSignIn(context, joining: true),
                          fill: Colors.white.withValues(alpha: .09),
                          colour: Colors.white,
                          wide: true,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const _Links(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _hero() => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 16, bottom: 10),
              child: Hero(
                tag: brandTag,
                child: FittedBox(child: AppLogo(size: 58, ink: Colors.white)),
              ),
            ),
            _Orbit(
              size: math.min(
                box.maxWidth,
                (box.maxHeight - (box.maxHeight < 400 ? 100 : 220)).clamp(
                  170.0,
                  330.0,
                ),
              ),
            ),
            // Half a headline is worse than none on a very small screen.
            if (box.maxHeight >= 400)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 8),
                child: Column(
                  children: [
                    const _In(at: 1, child: _Headline()),
                    const SizedBox(height: 8),
                    _In(
                      at: 2,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          inOneLine,
                          style: tx(15.5, Stage.muted, height: 1.45),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// The website's headline, on one quiet line.
class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    final style = score(38, Colors.white, tracking: .025);
    return Semantics(
      header: true,
      label: 'Know every athlete.',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            Text('KNOW EVERY ', textScaler: TextScaler.noScaling, style: style),
            _Shimmer(
              child: Text(
                'ATHLETE.',
                textScaler: TextScaler.noScaling,
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The website's blue to violet, drifting across the word.
class _Shimmer extends StatefulWidget {
  const _Shimmer({required this.child});

  final Widget child;

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );

  static const _colours = [
    Color(0xFF60A5FA),
    Color(0xFF6366F1),
    Color(0xFFA78BFA),
    Color(0xFF60A5FA),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    stillness(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        // Twice as wide as the word, so the end meets the beginning.
        shaderCallback: (r) =>
            const LinearGradient(
              colors: _colours,
              tileMode: TileMode.repeated,
            ).createShader(
              Rect.fromLTWH(r.left - r.width * 2 * _c.value, 0, r.width * 2, 1),
            ),
        child: child,
      ),
    ),
  );
}

/// The four answers of a check-in circling the score they make. Each sends its
/// light inwards, and every few seconds another made-up morning comes round.
class _Orbit extends StatefulWidget {
  const _Orbit({required this.size});

  final double size;

  @override
  State<_Orbit> createState() => _OrbitState();
}

class _OrbitState extends State<_Orbit> with TickerProviderStateMixin {
  /// The score, its level, what it means, and the answers behind it.
  static const _mornings = [
    (87, 'green', 'Good to go', [9, 8, 2, 9]),
    (64, 'yellow', 'Go a little easier', [7, 5, 4, 7]),
    (41, 'red', 'Rest today', [4, 5, 8, 5]),
  ];

  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 48),
  );
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  Timer? _next;
  int _at = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _next?.cancel();
    if (stillness(context)) {
      _turn.stop();
      _open.value = 1;
      return;
    }
    _turn.repeat();
    _open.forward();
    _next = Timer.periodic(const Duration(milliseconds: 4200), (_) {
      if (TickerMode.valuesOf(context).enabled) {
        setState(() => _at = (_at + 1) % _mornings.length);
      }
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _turn.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (value, risk, title, answers) = _mornings[_at];
    final still = stillness(context);
    final badge = widget.size * .155;
    final orbit = (widget.size - badge) / 2;
    final dial = widget.size * .6;
    return Semantics(
      label: 'An example of a ready to train score',
      excludeSemantics: true,
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: Stage.risk(risk)),
            duration: Duration(milliseconds: still ? 0 : 900),
            builder: (_, colour, middle) => AnimatedBuilder(
              animation: Listenable.merge([_turn, _open]),
              child: middle,
              builder: (_, middle) {
                final out = Curves.easeOutBack.transform(_open.value);
                // A slow swing in from the side as they spread out.
                final from =
                    math.pi * (2 * _turn.value - .75 - .6 * (1 - _open.value));
                Offset spot(int i) =>
                    Offset.fromDirection(from + i * math.pi / 2, orbit * out);
                return CustomPaint(
                  painter: _OrbitPainter(
                    time: _turn.value,
                    shown: _open.value,
                    colour: colour!,
                    orbit: orbit * out,
                    dial: dial / 2,
                    from: from,
                    still: still,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      for (final (i, m) in Metric.all.indexed)
                        Transform.translate(
                          offset: spot(i),
                          child: Opacity(
                            opacity: _open.value,
                            child: _Answer(m, answers[i], size: badge),
                          ),
                        ),
                      SizedBox.square(
                        dimension: dial,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: value.toDouble(), begin: 0),
                          duration: Duration(milliseconds: still ? 0 : 1300),
                          curve: Curves.easeInOutCubic,
                          child: middle,
                          builder: (_, v, middle) => CustomPaint(
                            painter: DialPainter(
                              v / 100,
                              colour,
                              Stage.track,
                              dial * .062,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${v.round()}',
                                  textScaler: TextScaler.noScaling,
                                  style: score(dial * .4, Colors.white),
                                ),
                                middle!,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: still ? 0 : 500),
              child: Text(
                title,
                key: ValueKey(_at),
                textScaler: TextScaler.noScaling,
                style: tx(dial * .072, Stage.muted, weight: FontWeight.w500),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One answer: its icon, with a ring filled as far as it was rated.
class _Answer extends StatelessWidget {
  const _Answer(this.metric, this.value, {required this.size});

  final Metric metric;
  final int value;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value / 10),
    duration: Duration(milliseconds: stillness(context) ? 0 : 1100),
    curve: Curves.easeInOutCubic,
    child: Center(child: MetricIcon(metric, size: size * .46)),
    builder: (_, v, child) => Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF1B1D38),
      ),
      child: CustomPaint(
        painter: DialPainter(v, metric.track, Stage.track, size * .065),
        child: child,
      ),
    ),
  );
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({
    required this.time,
    required this.shown,
    required this.colour,
    required this.orbit,
    required this.dial,
    required this.from,
    required this.still,
  });

  /// One slow turn, 0 to 1. Everything quicker repeats a whole number of
  /// times in it, so nothing jumps when it starts again.
  final double time;
  final double shown;
  final Color colour;
  final double orbit;
  final double dial;
  final double from;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final breath = .5 + .5 * math.sin(time * 12 * 2 * math.pi);
    final glow = dial * (1.45 + .12 * breath);
    canvas.drawCircle(
      centre,
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            colour.withValues(alpha: (.26 + .08 * breath) * shown),
            colour.withValues(alpha: 0),
          ],
          stops: const [.35, 1],
        ).createShader(Rect.fromCircle(center: centre, radius: glow)),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(
      centre,
      orbit,
      line..color = Colors.white.withValues(alpha: .1 * shown),
    );
    if (still) return;

    // A ripple leaving the score.
    final ripple = (time * 16) % 1;
    canvas.drawCircle(
      centre,
      dial + (orbit - dial) * Curves.easeOut.transform(ripple),
      line..color = colour.withValues(alpha: .4 * (1 - ripple) * shown),
    );

    // Each answer's light, on its way in.
    for (final (i, m) in Metric.all.indexed) {
      final t = (time * 20 + i / 4) % 1;
      final way = Offset.fromDirection(from + i * math.pi / 2);
      final fade = math.sin(t * math.pi) * shown;
      for (var k = 0; k < 7; k++) {
        final at = Curves.easeIn.transform((t - k * .03).clamp(0, 1));
        canvas.drawCircle(
          centre + way * (orbit + (dial - orbit) * at),
          2.8 - k * .3,
          Paint()..color = m.track.withValues(alpha: fade * (1 - k / 7)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.time != time || old.shown != shown || old.colour != colour;
}

/// Rises into place, each a beat after the one above it.
class _In extends StatelessWidget {
  const _In({required this.at, required this.child});

  final int at;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
    duration: Duration(milliseconds: 900 + at * 130),
    curve: Interval(.3 + at * .06, 1, curve: Curves.easeOutCubic),
    child: child,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 26 * (1 - t)), child: child),
    ),
  );
}

/// The legal pages open on the website, so there is only ever one version.
class _Links extends StatelessWidget {
  const _Links();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      for (final (label, page) in const [
        ('Terms', 'terms'),
        ('Privacy', 'privacy'),
        ('Refunds', 'refund'),
        ('Contact', 'contact'),
      ])
        Semantics(
          link: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => launchUrl(
              Uri.parse('${AppConfig.siteUrl}/$page'),
              mode: LaunchMode.inAppBrowserView,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Text(label, style: tx(13, Stage.faint)),
            ),
          ),
        ),
    ],
  );
}
