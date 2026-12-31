import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../../core/utils/json.dart';
import '../application/skating_plan.dart';
import 'skating_view.dart' show DrillPicture, openLesson;

/// The session at the track, one drill at a time: the picture, what to call
/// out, and a clock for the sets and the rest.
class SkatingRun extends StatefulWidget {
  const SkatingRun(this.plan, {super.key});

  final Json plan;

  static Future<void> open(BuildContext context, Json plan) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => SkatingRun(plan),
        ),
      );

  @override
  State<SkatingRun> createState() => _SkatingRunState();
}

class _SkatingRunState extends State<SkatingRun>
    with SingleTickerProviderStateMixin {
  late final _drills = planDrills(widget.plan);
  final _scroll = ScrollController();
  int _at = 0;
  DrillStep _step = (set: 1, rest: false);

  // Keeps real time also when the phone is set to less motion.
  late final _clock =
      AnimationController(
        vsync: this,
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((s) {
        if (s != AnimationStatus.completed) return;
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
        _advance();
      });

  Json get _drill => _drills[_at].drill;
  int? get _seconds => stepSeconds(_step, _drill);

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void dispose() {
    _clock.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _reset() => _clock
    ..stop()
    ..duration = Duration(seconds: _seconds ?? 1)
    ..value = 0;

  void _go(int i) {
    if (i >= _drills.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _at = i < 0 ? 0 : i;
      _step = (set: 1, rest: false);
      _reset();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _advance() {
    final next = _drill['sets'] == null ? null : nextStep(_step, _drill);
    if (next == null) return _go(_at + 1);
    setState(() {
      _step = next;
      _reset();
    });
    // The rest starts by itself. The next set waits for the coach.
    if (next.rest) _clock.forward();
  }

  @override
  Widget build(BuildContext context) {
    final d = _drill;
    final key = d['sets'] == null ? null : planShows(d);
    final look = d['look_for'];
    final last = _at == _drills.length - 1;
    final timed = _seconds != null;
    return Scaffold(
      backgroundColor: Stage.page,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      label: 'Drill ${_at + 1} of ${_drills.length}',
                      child: Row(
                        children: [
                          for (var i = 0; i < _drills.length; i++)
                            Expanded(
                              child: Container(
                                height: 5,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: i < _at
                                      ? Tw.emerald500
                                      : i == _at
                                      ? Tw.indigo500
                                      : Stage.track,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: [
                  if (key is String) ...[
                    DrillPicture(
                      key,
                      // Leaves the clock in view on a small phone.
                      height: MediaQuery.sizeOf(context).height * .22,
                      radius: 22,
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    '${_drills[_at].block}, ${_at + 1} of ${_drills.length}',
                    style: tx(13.5, Stage.muted),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${d['name']}',
                    style: tx(
                      27,
                      Colors.white,
                      weight: bold,
                      tracking: tight,
                      height: 1.2,
                    ),
                  ),
                  if (key != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        dose(d),
                        style: tx(15, Stage.risk(null), weight: semibold),
                      ),
                    ),
                  if (key != null && d['lesson'] == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        '${d['setup']}',
                        style: tx(15, Colors.white, height: 1.5),
                      ),
                    ),
                  const SizedBox(height: 16),
                  _timer(d, timed),
                  const SizedBox(height: 18),
                  if (key == null) ...[
                    Text(
                      '${d['setup']}',
                      style: tx(16, Colors.white, height: 1.5),
                    ),
                    if (d['safety'] case final String safety)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          safety,
                          style: tx(15, Stage.risk('yellow'), height: 1.45),
                        ),
                      ),
                  ] else ...[
                    for (final c in '${d['coaching_cue']}'.split('. '))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Text(
                          '“$c”',
                          style: tx(
                            18,
                            Colors.white,
                            weight: semibold,
                            height: 1.3,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    if (look is List)
                      for (final l in look)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Text(
                            '$l',
                            style: tx(14.5, Stage.muted, height: 1.45),
                          ),
                        ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppButton(
                        'Watch in 3D',
                        icon: Icons.view_in_ar_rounded,
                        onTap: () => openLesson(key),
                        colour: Colors.white,
                        fill: Stage.track,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      'Back',
                      onTap: _at == 0 ? null : () => _go(_at - 1),
                      colour: _at == 0 ? Stage.faint : Colors.white,
                      border: Stage.track,
                      wide: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      last ? 'Finish' : 'Next drill',
                      onTap: () => _go(_at + 1),
                      colour: Colors.white,
                      fill: Stage.track,
                      wide: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timer(Json d, bool timed) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _step.rest
          ? const Color(0xFF14284A)
          : Stage.track.withValues(alpha: .55),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      children: [
        Text(
          d['sets'] == null
              ? 'Time'
              : _step.rest
              ? 'Rest'
              : 'Set ${_step.set} of ${d['sets']}',
          style: tx(15, Colors.white, weight: semibold),
        ),
        const SizedBox(height: 4),
        if (timed)
          AnimatedBuilder(
            animation: _clock,
            builder: (_, _) => Text(
              clockText((_seconds! * (1 - _clock.value)).ceil()),
              style: score(62, Colors.white),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              '${d['work']}',
              textAlign: TextAlign.center,
              style: tx(25, Colors.white, weight: bold, height: 1.25),
            ),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (timed) ...[
              Expanded(
                child: AppButton(
                  _clock.isAnimating
                      ? 'Pause'
                      : _clock.value > 0
                      ? 'Go on'
                      : 'Start',
                  onTap: () => setState(() {
                    _clock.isAnimating ? _clock.stop() : _clock.forward();
                  }),
                  fill: Tw.indigo600,
                  wide: true,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: AppButton(
                d['sets'] == null
                    ? 'Done'
                    : _step.rest
                    ? 'Skip rest'
                    : 'Set done',
                onTap: _advance,
                colour: Colors.white,
                fill: timed ? Stage.track : Tw.indigo600,
                wide: true,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
