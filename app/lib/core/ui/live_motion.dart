import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../widgets/motion.dart' show stillness;
import 'reveal.dart' show OnSeen;
import 'tw.dart';

/// The livelier motion: a light running laps of the track, a highlight that
/// glides between choices, a tick that draws itself. All of it keeps still
/// for people whose phone asks for less motion.

/// Runs a lap every few seconds and rests in between, so a page is not
/// always moving. [builder] gets how far round it is: 0 and 1 are at rest.
class LapClock extends StatefulWidget {
  const LapClock({super.key, required this.builder, this.wait = 700});

  /// Milliseconds before the first lap.
  final int wait;
  final Widget Function(BuildContext context, Animation<double> lap) builder;

  @override
  State<LapClock> createState() => _LapClockState();
}

class _LapClockState extends State<LapClock>
    with SingleTickerProviderStateMixin {
  late final _lap =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 4200),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _in(2200);
      });
  Timer? _next;

  void _in(int ms) => _next = Timer(Duration(milliseconds: ms), () {
    if (mounted) _lap.forward(from: 0);
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (stillness(context)) {
      _next?.cancel();
      _next = null;
      _lap.value = 0;
    } else if (_next == null) {
      _in(widget.wait);
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    _lap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _lap);
}

/// One lap of a running track inside [box]: from the middle of the bottom
/// straight, anticlockwise, as races are run.
Path trackLap(Rect box) {
  final r = box.height / 2;
  final cx = box.center.dx;
  return Path()
    ..moveTo(cx, box.bottom)
    ..lineTo(box.right - r, box.bottom)
    ..arcTo(
      Rect.fromCircle(center: Offset(box.right - r, box.top + r), radius: r),
      math.pi / 2,
      -math.pi,
      false,
    )
    ..lineTo(box.left + r, box.top)
    ..arcTo(
      Rect.fromCircle(center: Offset(box.left + r, box.top + r), radius: r),
      -math.pi / 2,
      -math.pi,
      false,
    )
    ..lineTo(cx, box.bottom);
}

/// The lanes of a track behind a page's opening. They open up with the page,
/// and every few seconds a few lights race past on them.
class TrackLanes extends StatelessWidget {
  const TrackLanes({
    super.key,
    this.light = Tw.indigo500,
    this.line,
    this.lanes = 5,
    this.gap = 26,
    this.centre = const Offset(.86, .3),
    this.wait = 700,
    this.glow = 1,
  });

  final Color light;
  final Color? line;
  final int lanes;

  /// Between one lane and the next.
  final double gap;

  /// The middle of the track, as a share of the width and height.
  final Offset centre;
  final int wait;

  /// How bright the lights are, 0–1. Lower where they pass behind words.
  final double glow;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: LapClock(
        wait: wait,
        builder: (context, lap) => OnSeen(
          builder: (context, open, _) => CustomPaint(
            size: Size.infinite,
            painter: _LanesPainter(
              light: light,
              glow: glow,
              line:
                  line ??
                  (Look.isDark
                      ? Colors.white.withValues(alpha: .07)
                      : light.withValues(alpha: .13)),
              lanes: lanes,
              gap: gap,
              centre: centre,
              open: open,
              lap: lap,
            ),
          ),
        ),
      ),
    ),
  );
}

class _LanesPainter extends CustomPainter {
  _LanesPainter({
    required this.light,
    required this.glow,
    required this.line,
    required this.lanes,
    required this.gap,
    required this.centre,
    required this.open,
    required this.lap,
  }) : super(repaint: lap);

  final Color light, line;
  final int lanes;
  final double gap, open, glow;
  final Offset centre;
  final Animation<double> lap;

  /// Which lanes the lights run in, and when each sets off.
  static const _runners = [(1, .0), (3, .16), (2, .3)];

  Path _lane(Size size, int i) {
    final c = Offset(size.width * centre.dx, size.height * centre.dy);
    final half = (44 + gap * i) * (.6 + .4 * open);
    return trackLap(
      Rect.fromCenter(center: c, width: half * 2 + 120, height: half * 2),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = line.withValues(alpha: line.a * open);
    for (var i = 0; i < lanes; i++) {
      canvas.drawPath(_lane(size, i), pen);
    }
    for (final (lane, wait) in _runners) {
      if (lane >= lanes) continue;
      final p = ((lap.value - wait) / .68).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final m = _lane(size, lane).computeMetrics().first;
      final head = Curves.easeInOut.transform(p) * m.length;
      // Sets off and arrives softly.
      final seen = math.min(1.0, math.min(p, 1 - p) * 8);
      paintRunner(
        canvas,
        (back) =>
            m.getTangentForOffset((head - back) % m.length)?.position ??
            Offset.zero,
        light.withValues(alpha: seen * glow),
        trail: math.min(130, head),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LanesPainter old) =>
      old.open != open || old.light != light || old.line != line;
}

/// A small light with a fading trail. [at] gives the place that many pixels
/// behind it.
void paintRunner(
  Canvas canvas,
  Offset Function(double back) at,
  Color light, {
  double trail = 130,
}) {
  const parts = 16;
  final pen = Paint()
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round;
  var from = at(trail);
  for (var i = 1; i <= parts; i++) {
    final to = at(trail * (1 - i / parts));
    canvas.drawLine(
      from,
      to,
      pen
        ..color = light.withValues(
          alpha: light.a * .75 * math.pow(i / parts, 2),
        ),
    );
    from = to;
  }
  canvas
    ..drawCircle(
      from,
      9,
      Paint()..color = light.withValues(alpha: light.a * .2),
    )
    ..drawCircle(from, 3.4, Paint()..color = light)
    ..drawCircle(
      from,
      1.6,
      Paint()..color = Colors.white.withValues(alpha: light.a),
    );
}

/// Choices in one rounded bar, with a highlight that glides to the picked
/// one. Every choice gets the same width.
class GlideBar extends StatelessWidget {
  const GlideBar({
    super.key,
    required this.options,
    required this.picked,
    required this.onPick,
    this.icons,
  });

  final List<String> options;
  final List<IconData>? icons;
  final int picked;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Container(
    height: 46,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Tw.gray850,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Stack(
      children: [
        AnimatedAlign(
          duration: Duration(milliseconds: stillness(context) ? 0 : 420),
          curve: const Cubic(.2, 1.1, .3, 1),
          alignment: Alignment(
            options.length < 2 ? 0 : -1 + 2 * picked / (options.length - 1),
            0,
          ),
          child: FractionallySizedBox(
            widthFactor: 1 / options.length,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Look.isDark ? Tw.gray600 : Tw.gray800,
                borderRadius: BorderRadius.circular(99),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, o) in options.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == picked,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onPick(i),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icons != null) ...[
                          Icon(
                            icons![i],
                            size: 16,
                            color: i == picked ? Tw.ink : Tw.gray500,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 240),
                            style: tx(
                              13.5,
                              i == picked ? Tw.ink : Tw.gray500,
                              weight: semibold,
                              height: 1.2,
                            ),
                            // A long one gets smaller rather than cut off.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                child: Text(o, maxLines: 1),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Choices that wrap over lines, with one highlight that glides to the
/// picked one.
class GlidePills extends StatefulWidget {
  const GlidePills({
    super.key,
    required this.options,
    required this.picked,
    required this.onPick,
    this.icons,
    this.colour = Tw.indigo600,
  });

  final List<String> options;
  final List<IconData>? icons;

  /// -1 while nothing is picked.
  final int picked;
  final ValueChanged<int> onPick;
  final Color colour;

  @override
  State<GlidePills> createState() => _GlidePillsState();
}

class _GlidePillsState extends State<GlidePills> {
  final _keys = <GlobalKey>[];
  final _wrap = GlobalKey();
  List<Rect> _at = const [];

  void _measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final wrap = _wrap.currentContext?.findRenderObject();
    if (wrap is! RenderBox || !wrap.hasSize) return;
    final at = [
      for (final k in _keys.take(widget.options.length))
        if (k.currentContext?.findRenderObject() case final RenderBox pill)
          pill.localToGlobal(Offset.zero, ancestor: wrap) & pill.size,
    ];
    if (!listEquals(at, _at)) setState(() => _at = at);
  });

  @override
  Widget build(BuildContext context) {
    while (_keys.length < widget.options.length) {
      _keys.add(GlobalKey());
    }
    final picked = widget.picked;
    return LayoutBuilder(
      builder: (context, _) {
        _measure();
        return Stack(
          children: [
            for (final r in _at)
              Positioned.fromRect(
                rect: r,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Tw.gray850,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            if (picked >= 0 && picked < _at.length)
              AnimatedPositioned.fromRect(
                rect: _at[picked],
                duration: Duration(milliseconds: stillness(context) ? 0 : 480),
                curve: const Cubic(.2, 1.1, .3, 1),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.colour,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: [
                      BoxShadow(
                        color: widget.colour.withValues(alpha: .3),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
            Wrap(
              key: _wrap,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, o) in widget.options.indexed)
                  Semantics(
                    key: _keys[i],
                    button: true,
                    selected: i == picked,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onPick(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 11,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.icons != null) ...[
                              Icon(
                                widget.icons![i],
                                size: 17,
                                color: i == picked ? Colors.white : Tw.gray400,
                              ),
                              const SizedBox(width: 7),
                            ],
                            Flexible(
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 240),
                                style: tx(
                                  14,
                                  i == picked ? Colors.white : Tw.gray300,
                                  weight: semibold,
                                  height: 1.2,
                                ),
                                child: Text(o),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// A ring that closes and then a tick that draws itself inside it.
class DrawnTick extends StatelessWidget {
  const DrawnTick({super.key, this.size = 96, this.colour = Tw.emerald500});

  final double size;
  final Color colour;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 1100),
    builder: (_, t, _) =>
        CustomPaint(size: Size.square(size), painter: _TickPainter(t, colour)),
  );
}

class _TickPainter extends CustomPainter {
  const _TickPainter(this.t, this.colour);

  final double t;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final ring = Curves.easeInOutCubic.transform((t / .6).clamp(0, 1));
    final tick = Curves.easeOutCubic.transform(((t - .5) / .5).clamp(0, 1));
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .06
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = colour;
    canvas
      ..drawCircle(
        size.center(Offset.zero),
        w / 2,
        Paint()..color = colour.withValues(alpha: .12 * ring),
      )
      ..drawArc(
        (Offset.zero & size).deflate(w * .03),
        -math.pi / 2,
        math.pi * 2 * ring,
        false,
        pen,
      );
    if (tick <= 0) return;
    final path = Path()
      ..addPolygon([
        Offset(w * .3, w * .52),
        Offset(w * .44, w * .66),
        Offset(w * .71, w * .37),
      ], false);
    final m = path.computeMetrics().first;
    canvas.drawPath(m.extractPath(0, m.length * tick), pen);
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.t != t || old.colour != colour;
}
