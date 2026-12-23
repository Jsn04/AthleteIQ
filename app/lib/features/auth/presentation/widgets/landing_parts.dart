import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/sport_style.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/motion.dart';

/// The website's three numbers, counting up once as they arrive.
class PortalStats extends StatefulWidget {
  const PortalStats({super.key});

  static const _items = [
    ('3 min', 3, 'Squad logged', '3 minute squad log'),
    ('15+', 15, 'Sports', '15 plus sports'),
    ('100', 100, 'Readiness scale', '100 point readiness'),
  ];

  @override
  State<PortalStats> createState() => _PortalStatsState();
}

class _PortalStatsState extends State<PortalStats>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // A still phone gets the final numbers, not a frozen zero.
    if (stillness(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colours = [AppColors.primaryDark, AppColors.sky, AppColors.success];
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_c.value);
        return Row(
          children: [
            for (var i = 0; i < PortalStats._items.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Semantics(
                  label: PortalStats._items[i].$4,
                  excludeSemantics: true,
                  child: _chip(
                    // Count the digits up, keeping whatever the label wraps
                    // around them ("3 min", "15+").
                    text: PortalStats._items[i].$1.replaceFirst(
                      '${PortalStats._items[i].$2}',
                      '${(PortalStats._items[i].$2 * t).round()}',
                    ),
                    label: PortalStats._items[i].$3,
                    colour: colours[i],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _chip({
    required String text,
    required String label,
    required Color colour,
  }) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      color: Brand.fill03,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: AppColors.hairline),
    ),
    child: Column(
      children: [
        Text(text, style: AppType.display(24, color: colour)),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.body(11.5, color: AppColors.inkFaint),
        ),
      ],
    ),
  );
}

/// The website's feature words, sliding past forever behind a soft fade at
/// both edges. Says what the product does without a paragraph to read.
class FeatureTicker extends StatefulWidget {
  const FeatureTicker({super.key, this.running = true});

  /// False once the hero has scrolled off. A ticker nobody can see is
  /// still a repaint every frame.
  final bool running;

  static const words = [
    'WORKLOAD MANAGEMENT',
    'INJURY SIGNALS',
    'SESSION LOGGING',
    'READINESS SCORES',
    'PARENT INSIGHTS',
    'SQUAD ANALYTICS',
    'ACWR TRACKING',
    'MENTAL PERFORMANCE',
    'DRILL PLANNING',
  ];

  @override
  State<FeatureTicker> createState() => _FeatureTickerState();
}

class _FeatureTickerState extends State<FeatureTicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    // One full pass of the word list. Slow enough to read a word as it goes.
    duration: const Duration(seconds: 36),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!stillness(context) && widget.running) _c.repeat();
  }

  @override
  void didUpdateWidget(FeatureTicker old) {
    super.didUpdateWidget(old);
    if (stillness(context)) return;
    if (widget.running && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.running && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 18,
    child: ShaderMask(
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          Colors.black,
          Colors.black,
          Colors.transparent,
        ],
        stops: [0, 0.08, 0.92, 1],
      ).createShader(rect),
      blendMode: BlendMode.dstIn,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) => ListView.builder(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          // The list is the words over and over; the controller walks a
          // fractional offset through it, so there is no seam to hide.
          controller: ScrollController(
            initialScrollOffset: _c.value * _loopWidth(context),
          ),
          itemCount: 10000,
          itemBuilder: (context, i) =>
              _word(FeatureTicker.words[i % FeatureTicker.words.length]),
        ),
      ),
    ),
  );

  /// Roughly how wide one pass of the word list is. Exactness does not
  /// matter: it only sets the speed.
  double _loopWidth(BuildContext context) => FeatureTicker.words.fold<double>(
    0,
    (sum, w) => sum + w.length * 7.4 + 30,
  );

  Widget _word(String word) => Row(
    children: [
      Text(word, style: AppType.eyebrow(size: 9.5, color: AppColors.inkFaint)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11),
        child: Container(
          width: 3,
          height: 3,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.5),
            shape: BoxShape.circle,
          ),
        ),
      ),
    ],
  );
}

/// Faint concentric rings from the top right, echoing a readiness gauge.
///
/// Ported from SAP's RinkRingsPainter, which is what gives that page its
/// depth: one gradient plus rings, rather than a flat field.
class IqRingsPainter extends CustomPainter {
  const IqRingsPainter({
    this.origin = const Offset(0.84, 0.08),
    this.spacing = 70,
    this.count = 8,
  });

  final Offset origin;
  final double spacing;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width * origin.dx, size.height * origin.dy);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      // Fainter than SAP's 14%: indigo is a darker ground than orange, and
      // at 14% the rings read as banding rather than texture.
      ..color = Colors.white.withValues(alpha: 0.06);
    for (var i = 1; i <= count; i++) {
      canvas.drawCircle(centre, spacing * i, paint);
    }
  }

  @override
  bool shouldRepaint(IqRingsPainter old) =>
      old.origin != origin || old.spacing != spacing || old.count != count;
}

/// A coverflow carousel of sport tiles: the centre tile is raised and
/// enlarged, the sides recede. Advances on its own and can be swiped.
///
/// Sized from the width it is given, never from the height left over. The
/// previous version sat in an Expanded and stretched each tile into a
/// 130 x 550 capsule on a tall phone.
class SportsCarousel extends StatefulWidget {
  const SportsCarousel({
    super.key,
    this.viewportFraction = 0.32,
    this.running = true,
  });

  /// How much of the width the centre tile takes.
  final double viewportFraction;

  /// False once the carousel has scrolled out of view, so the timer stops
  /// rather than advancing something nobody is looking at.
  final bool running;

  static const sports = [
    'Skating',
    'Football',
    'Cricket',
    'Badminton',
    'Basketball',
    'Gymnastics',
    'Tennis',
    'Swimming',
    'Athletics',
    'Hockey',
  ];

  @override
  State<SportsCarousel> createState() => _SportsCarouselState();
}

class _SportsCarouselState extends State<SportsCarousel> {
  static const _base = 100000;

  late final PageController _pc = PageController(
    viewportFraction: widget.viewportFraction,
    initialPage: _base,
  );
  Timer? _timer;
  double _page = _base.toDouble();

  /// Set while a finger is down, so the carousel does not slide out from
  /// under somebody who is looking at a tile.
  bool _held = false;

  @override
  void initState() {
    super.initState();
    _pc.addListener(() {
      final p = _pc.page;
      if (p != null && mounted) setState(() => _page = p);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SportsCarousel old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final wanted = widget.running && !stillness(context);
    if (wanted && _timer == null) {
      _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
        if (!mounted || _held || !_pc.hasClients) return;
        _pc.nextPage(
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeInOutCubic,
        );
      });
    } else if (!wanted) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  String _at(int i) {
    final list = SportsCarousel.sports;
    return list[((i % list.length) + list.length) % list.length];
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _held = true,
    onPointerUp: (_) => _held = false,
    onPointerCancel: (_) => _held = false,
    child: LayoutBuilder(
      builder: (context, box) {
        final current = _at(_page.round());
        final width = box.hasBoundedWidth
            ? box.maxWidth
            : MediaQuery.sizeOf(context).width;
        // Tiles are near-square; the strip is sized from the page width so
        // the tiles and dots sit together as one centred block.
        final pageW = width * widget.viewportFraction;
        final stripH = pageW * 1.08 + 28;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: stripH,
              child: PageView.builder(
                controller: _pc,
                // Let the centre tile's shadow fall past the strip.
                clipBehavior: Clip.none,
                itemBuilder: (context, i) {
                  final delta = (_page - i).abs();
                  final scale = (1 - delta * 0.28).clamp(0.62, 1.0);
                  final opacity = (1 - delta * 0.55).clamp(0.35, 1.0);
                  return Center(
                    child: Transform.scale(
                      scale: scale,
                      child: _Tile(
                        sport: _at(i),
                        raised: delta < 0.5,
                        opacity: opacity,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final sport in SportsCarousel.sports)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: sport == current ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: sport == current
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    ),
  );
}

/// One glass sport tile. The centred one is raised with a deeper shadow so
/// it reads as 3-D and lifts off the indigo.
///
/// SAP uses a painted illustration per discipline. There are no equivalent
/// artworks for AthleteIQ's sports, so this is the coded glass tile: a
/// frosted card with a large filled mark and the sport's name.
class _Tile extends StatelessWidget {
  const _Tile({required this.sport, this.raised = false, this.opacity = 1});

  final String sport;
  final bool raised;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final style = styleForSport(sport);
    return Semantics(
      label: sport,
      child: AspectRatio(
        aspectRatio: 0.95,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.14 * opacity),
                Colors.white.withValues(alpha: 0.04 * opacity),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18 * opacity),
            ),
            boxShadow: [
              BoxShadow(
                // Indigo-950, so the lift reads as depth in the gradient
                // rather than a grey drop shadow on top of it.
                color: const Color(0xFF312E81)
                    .withValues(alpha: (raised ? 0.45 : 0.22) * opacity),
                blurRadius: raised ? 26 : 12,
                offset: Offset(0, raised ? 14 : 6),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                style.icon,
                size: 56,
                color: Colors.white.withValues(alpha: opacity),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    sport.toUpperCase(),
                    maxLines: 1,
                    style: AppType.display(
                      18,
                      color: Colors.white.withValues(alpha: opacity),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
