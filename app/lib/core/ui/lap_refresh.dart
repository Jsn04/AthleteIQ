import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'live_motion.dart' show trackLap;
import 'tw.dart';

const _settle = Cubic(.22, 1, .36, 1);

/// Pull the page down to refresh it. The page makes room for a small track:
/// the pull runs one lap, and letting go keeps the light going round until
/// the new data is in. (Phones set to less motion get the plain spinner.)
class LapRefresh extends StatefulWidget {
  const LapRefresh({super.key, required this.onRefresh, required this.child});
  final Future<void> Function() onRefresh;

  /// The scrolling page. It must always scroll, even when it is short.
  final Widget child;

  @override
  State<LapRefresh> createState() => _LapRefreshState();
}

enum _Stage { idle, pulling, refreshing }

class _LapRefreshState extends State<LapRefresh> with TickerProviderStateMixin {
  /// How far down the finger goes for a refresh, and the room that opens.
  static const _need = 130.0, _room = 84.0;

  /// The light always finishes at least one lap.
  static const _oneLap = Duration(milliseconds: 1000);

  late final _gap = AnimationController.unbounded(vsync: this);
  late final _laps = AnimationController(vsync: this, duration: _oneLap);
  _Stage _stage = _Stage.idle;
  double _pull = 0;
  bool _firstLap = true;

  /// How far the page itself has stretched past its top (iPhones).
  double _stretched = 0;

  @override
  void initState() {
    super.initState();
    _laps.addStatusListener((s) {
      if (s != AnimationStatus.completed || _stage != _Stage.refreshing) return;
      _firstLap = false;
      _laps.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _gap.dispose();
    _laps.dispose();
    super.dispose();
  }

  /// The further the pull, the harder it gets.
  static double _give(double pull) =>
      _room * (1 - math.exp(-1.6 * pull / _need)) / (1 - math.exp(-1.6));

  void _close() {
    _stage = _Stage.idle;
    _gap.animateTo(
      0,
      duration: const Duration(milliseconds: 420),
      curve: _settle,
    );
  }

  Future<void> _refresh() async {
    _stage = _Stage.refreshing;
    _firstLap = true;
    unawaited(
      _gap.animateTo(
        _room,
        duration: const Duration(milliseconds: 260),
        curve: _settle,
      ),
    );
    unawaited(_laps.forward(from: 0));
    try {
      await Future.wait([widget.onRefresh(), Future<void>.delayed(_oneLap)]);
    } catch (_) {
      // The page shows its own "couldn't load" message.
    }
    if (!mounted) return;
    _close();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    _stretched = math.max(0, n.metrics.minScrollExtent - n.metrics.pixels);
    switch (n) {
      case ScrollStartNotification(dragDetails: _?)
          when _stage == _Stage.idle && n.metrics.extentBefore == 0:
        _stage = _Stage.pulling;
        _pull = 0;
      case _ when _stage != _Stage.pulling:
        break;
      case ScrollUpdateNotification(:final dragDetails, :final scrollDelta):
        if (dragDetails == null) {
          // Let go, and the page is springing back (iPhones).
          _letGo();
        } else {
          _pulled(-(scrollDelta ?? 0));
        }
      case OverscrollNotification(:final overscroll):
        _pulled(-overscroll);
      case ScrollEndNotification():
        _letGo();
    }
    return false;
  }

  void _pulled(double by) {
    final before = _pull;
    _pull = math.max(0, _pull + by);
    if (before < _need && _pull >= _need) HapticFeedback.lightImpact();
    _gap.value = _give(_pull);
  }

  void _letGo() => _pull >= _need ? _refresh() : _close();

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return RefreshIndicator(
        onRefresh: widget.onRefresh,
        color: Tw.indigo500,
        backgroundColor: Tw.gray800,
        child: widget.child,
      );
    }
    final top = MediaQuery.paddingOf(context).top;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: NotificationListener<OverscrollIndicatorNotification>(
        // Our own room opens instead of the phone's stretch or glow.
        onNotification: (n) {
          if (n.depth == 0 && n.leading) n.disallowIndicator();
          return false;
        },
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            AnimatedBuilder(
              animation: _gap,
              builder: (_, child) => Transform.translate(
                offset: Offset(0, math.max(0, _gap.value - _stretched)),
                child: child,
              ),
              child: widget.child,
            ),
            // On top: pages have a solid strip behind the clock, which moves
            // down with them.
            Positioned(
              top: top,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_gap, _laps]),
                  builder: (context, _) {
                    final shown = ((_gap.value - 34) / 30).clamp(0.0, 1.0);
                    if (shown == 0) return const SizedBox.shrink();
                    final refreshing = _stage == _Stage.refreshing;
                    return SizedBox(
                      height: _gap.value,
                      child: Center(
                        child: OverflowBox(
                          minHeight: 0,
                          maxHeight: _TrackPainter.size.height,
                          child: Opacity(
                            opacity: shown,
                            child: Semantics(
                              liveRegion: refreshing,
                              label: refreshing
                                  ? MaterialLocalizations.of(context)
                                        .refreshIndicatorSemanticLabel
                                  : null,
                              child: CustomPaint(
                                size: _TrackPainter.size,
                                painter: _TrackPainter(
                                  at: refreshing || _pull >= _need
                                      ? _laps.value
                                      : _pull / _need,
                                  // The line behind the light: the whole pull,
                                  // then it draws in to a trail.
                                  tail: refreshing || _pull >= _need
                                      ? (_firstLap
                                            ? 1 - 0.6 * _laps.value
                                            : 0.4)
                                      : _pull / _need,
                                  track: Tw.gray600,
                                  line: Tw.indigo500,
                                  ring: Tw.gray900,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small track: a light [at] this share of the lap, with a line of
/// [tail] (a share of the lap) behind it.
class _TrackPainter extends CustomPainter {
  _TrackPainter({
    required this.at,
    required this.tail,
    required this.track,
    required this.line,
    required this.ring,
  });
  final double at, tail;
  final Color track, line, ring;

  static const size = Size(96, 50);
  static const _stroke = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    final path = trackLap((Offset.zero & size).deflate(7));
    final lap = path.computeMetrics().first;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, pen..color = track);

    final head = at * lap.length;
    final back = head - tail * lap.length;
    pen.color = line;
    if (head > 0) {
      canvas.drawPath(lap.extractPath(math.max(0, back), head), pen);
    }
    // The part of the tail that is still on the lap before.
    if (back < 0) {
      canvas.drawPath(lap.extractPath(lap.length + back, lap.length), pen);
    }
    // The finish line, straight across the track.
    final finish = lap.getTangentForOffset(0)!.position;
    canvas.drawLine(
      finish - const Offset(0, _stroke),
      finish + const Offset(0, _stroke),
      Paint()
        ..strokeWidth = 2
        ..color = ring,
    );

    final dot = lap.getTangentForOffset(head)!.position;
    canvas
      ..drawCircle(dot, 6.5, Paint()..color = ring)
      ..drawCircle(dot, 4.6, Paint()..color = line);
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.at != at ||
      old.tail != tail ||
      old.track != track ||
      old.line != line ||
      old.ring != ring;
}
