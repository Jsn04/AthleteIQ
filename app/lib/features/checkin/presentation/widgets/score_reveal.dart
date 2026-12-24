import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/stage.dart';
import '../../../../core/widgets/motion.dart' show stillness;

/// The four answers circle an empty ring while the score is worked out, then
/// fall into it and the ring fills.
class ScoreReveal extends StatefulWidget {
  const ScoreReveal({
    super.key,
    required this.form,
    required this.value,
    required this.colour,
    required this.waiting,
  });

  final Map<String, int> form;
  final num? value;
  final Color colour;
  final bool waiting;

  @override
  State<ScoreReveal> createState() => _ScoreRevealState();
}

class _ScoreRevealState extends State<ScoreReveal>
    with TickerProviderStateMixin {
  static const _box = 236.0, _ring = 132.0, _chip = 48.0;

  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  late final _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..addStatusListener(_landed);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(ScoreReveal old) {
    super.didUpdateWidget(old);
    _run();
  }

  void _run() {
    final still = stillness(context);
    if (still) {
      _turn.stop();
      if (widget.value != null) _fall.value = 1;
      return;
    }
    if (widget.waiting) {
      if (!_turn.isAnimating) _turn.repeat();
    } else if (widget.value == null) {
      _turn.stop();
    } else if (_fall.isDismissed) {
      _fall.forward();
    }
  }

  void _landed(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    _turn.stop();
    if (!mounted) return;
    if (!stillness(context)) HapticFeedback.mediumImpact();
    setState(() {});
  }

  @override
  void dispose() {
    _turn.dispose();
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = _fall.isCompleted && widget.value != null;
    return Semantics(
      label: widget.value == null
          ? 'Ready to train: no score yet'
          : 'Ready to train: ${widget.value} out of 100',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: _box,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // The ring grows into the room the answers leave.
            AnimatedScale(
              scale: done ? 1.4 : 1,
              duration: Duration(milliseconds: stillness(context) ? 0 : 700),
              curve: Curves.easeOutBack,
              child: Dial(
                key: ValueKey(done),
                value: done ? widget.value : null,
                colour: widget.colour,
                size: _ring,
                stroke: 10,
                track: Stage.track,
                child: Figure(
                  done ? widget.value : '–',
                  style: score(54, Colors.white),
                ),
              ),
            ),
            if (!done)
              AnimatedBuilder(
                animation: Listenable.merge([_turn, _fall]),
                builder: (_, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    for (final (i, m) in Metric.all.indexed) _answer(i, m),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _answer(int i, Metric m) {
    // One after another, each on a tightening curve.
    final t = Interval(
      i * .12,
      .64 + i * .12,
      curve: Curves.easeInCubic,
    ).transform(_fall.value);
    final angle =
        -math.pi * .75 + i * math.pi / 2 + _turn.value * math.pi * 2 + t * 1.5;
    final reach = (_box - _chip) / 2 * (1 - t);
    return Transform.translate(
      offset: Offset(math.cos(angle), math.sin(angle)) * reach,
      child: Opacity(
        opacity: (1 - math.max(0, t - .7) / .3).clamp(0, 1),
        child: Transform.scale(
          scale: 1 - t * .55,
          child: Container(
            width: _chip,
            height: _chip,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color.lerp(Stage.page, m.track, .3),
              border: Border.all(color: m.track, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              '${widget.form[m.key] ?? '–'}',
              textScaler: TextScaler.noScaling,
              style: score(24, Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
