import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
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

/// The front door: the brand, the website's headline as a poster, and the
/// two ways in, always within reach of a thumb.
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
              centre: Offset(.86, .16),
              lanes: 9,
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 22),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Hero(
                  tag: brandTag,
                  child: FittedBox(child: AppLogo(size: 62, ink: Colors.white)),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Poster(),
                const SizedBox(height: 16),
                _In(
                  at: 1,
                  child: Text(
                    'Wellness, workload and injury signals for your whole squad.',
                    style: tx(16, Stage.muted, height: 1.45),
                  ),
                ),
                if (box.maxHeight > 430) ...[
                  const SizedBox(height: 20),
                  const _In(at: 2, child: _Glance()),
                ],
              ],
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    ),
  );
}

/// The website's headline, each line as wide as the screen.
class _Poster extends StatelessWidget {
  const _Poster();

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: 'Know every athlete. Every session.',
    excludeSemantics: true,
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Line('KNOW EVERY', at: 0),
        _Line('ATHLETE.', at: 1, shimmer: true),
        _Line('EVERY SESSION.', at: 2),
      ],
    ),
  );
}

/// One line, rising out from behind its own edge.
class _Line extends StatelessWidget {
  const _Line(this.text, {required this.at, this.shimmer = false});

  final String text;
  final int at;
  final bool shimmer;

  @override
  Widget build(BuildContext context) {
    final line = FittedBox(
      fit: BoxFit.fitWidth,
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        // The type leaves room for tails that capitals do not have.
        style: score(100, Colors.white, tracking: .012).copyWith(height: .88),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: ClipRect(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
          duration: Duration(milliseconds: 820 + at * 120),
          curve: Interval(at * .13, 1, curve: const Cubic(.2, .8, .2, 1)),
          child: shimmer ? _Shimmer(child: line) : line,
          builder: (_, t, child) => FractionalTranslation(
            translation: Offset(0, 1.05 * (1 - t)),
            child: child,
          ),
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

/// What a coach gets from a check-in, a few made-up mornings in turn.
class _Glance extends StatefulWidget {
  const _Glance();

  @override
  State<_Glance> createState() => _GlanceState();
}

class _GlanceState extends State<_Glance> {
  static const _mornings = [
    (87, 'green', 'Ready to train', 'Slept well, legs feel fresh'),
    (64, 'yellow', 'Go a little easier', 'Two short nights in a row'),
    (41, 'red', 'Rest today', 'Sore, and the load is climbing'),
  ];
  Timer? _next;
  int _at = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _next?.cancel();
    if (stillness(context)) return;
    _next = Timer.periodic(const Duration(milliseconds: 3600), (_) {
      if (TickerMode.valuesOf(context).enabled) {
        setState(() => _at = (_at + 1) % _mornings.length);
      }
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (value, risk, title, text) = _mornings[_at];
    final colour = Stage.risk(risk);
    return Semantics(
      label: 'An example of a readiness score',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .06),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: .09)),
        ),
        child: Row(
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.toDouble()),
              duration: Duration(milliseconds: stillness(context) ? 0 : 1100),
              curve: Curves.easeInOutCubic,
              builder: (_, v, _) => TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: colour),
                duration: const Duration(milliseconds: 700),
                builder: (_, c, _) => SizedBox.square(
                  dimension: 66,
                  child: CustomPaint(
                    painter: DialPainter(v / 100, c!, Stage.track, 6),
                    child: Center(
                      child: Text(
                        '${v.round()}',
                        textScaler: TextScaler.noScaling,
                        style: score(28, Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: stillness(context) ? 0 : 420),
                transitionBuilder: (child, t) => FadeTransition(
                  opacity: t,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .25),
                      end: Offset.zero,
                    ).animate(t),
                    child: child,
                  ),
                ),
                layoutBuilder: (now, before) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...before, ?now],
                ),
                child: Column(
                  key: ValueKey(_at),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: tx(17, Colors.white, weight: bold, height: 1.3),
                    ),
                    const SizedBox(height: 2),
                    Text(text, style: tx(13.5, Stage.muted, height: 1.35)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
