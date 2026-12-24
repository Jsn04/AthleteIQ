import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/format.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/ui/step_lanes.dart';
import '../../../core/widgets/motion.dart' show PressScale, stillness;
import '../../athlete/application/athlete_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';
import '../../performance/data/performance.dart' show ratingWords;
import '../../profile/presentation/widgets/athlete_avatar.dart';

/// Logs today's session for everybody marked present, one athlete at a time.
Future<void> showBulkLog(BuildContext context, List<Json> athletes) =>
    showSheet<void>(context, builder: (_) => BulkLog(athletes));

const _efforts = [
  ('Light', 'Easy', 'Low', 4, Tw.emerald500, Icons.directions_walk_rounded),
  ('Medium', 'Normal', 'Medium', 6, Tw.amber500, Icons.directions_run_rounded),
  ('Heavy', 'Hard', 'High', 8, Tw.rose500, Icons.local_fire_department_rounded),
];

/// What the coach said about one athlete's session.
class EffortEntry {
  int effort = 1;
  bool satOut = false;

  /// How well they trained, out of 5, when the coach said.
  int? rating;
  final note = TextEditingController();

  /// One row for the server. Sitting out is logged as no work at all, so it
  /// cannot count towards their training load.
  Json row(String name, int minutes) {
    final (_, _, intensity, rpe, _, _) = _efforts[effort];
    final said = note.text.trim();
    return {
      'athlete_name': name.trim(),
      'intensity': satOut ? 'Low' : intensity,
      'duration': satOut ? 0 : minutes,
      'rpe': satOut ? 0 : rpe,
      'coach_notes': satOut ? 'Sat out. $said'.trim() : said,
      'attended': !satOut,
      if (!satOut && rating != null) 'rating': rating,
    };
  }
}

enum _Step { setup, swipe, review, done }

class BulkLog extends ConsumerStatefulWidget {
  const BulkLog(this.athletes, {super.key});

  final List<Json> athletes;

  @override
  ConsumerState<BulkLog> createState() => _BulkLogState();
}

class _BulkLogState extends ConsumerState<BulkLog> {
  late final _entries = [for (final _ in widget.athletes) EffortEntry()];
  final _minutes = TextEditingController(text: '90');
  static const _lengths = [45, 60, 90, 120];
  _Step _step = _Step.setup;
  int _at = 0;
  bool _noting = false;
  bool _busy = false;
  String? _error;

  int get _count => widget.athletes.length;
  int? get _duration {
    final n = int.tryParse(_minutes.text.trim());
    return n == null || n < 10 || n > 300 ? null : n;
  }

  String _name(int i) => '${widget.athletes[i]['name'] ?? ''}';

  @override
  void dispose() {
    _minutes.dispose();
    for (final e in _entries) {
      e.note.dispose();
    }
    super.dispose();
  }

  void _open(int i) => setState(() {
    _at = i;
    _step = _Step.swipe;
    _noting = _entries[i].note.text.isNotEmpty;
  });

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    final minutes = _duration;
    if (me == null || minutes == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(squadRepositoryProvider)
          .logSession(
            me.academyId,
            minutes: minutes,
            logs: [
              for (final (i, e) in _entries.indexed) e.row(_name(i), minutes),
            ],
          );
      HapticFeedback.mediumImpact();
      ref.invalidate(sessionStatusProvider);
      refreshVerdicts(ref);
      if (!mounted) return;
      setState(() => _step = _Step.done);
      await Future<void>.delayed(const Duration(milliseconds: 1800));
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Back steps back through the squad before it closes anything.
    canPop: _step == _Step.setup || _step == _Step.done,
    onPopInvokedWithResult: (popped, _) {
      if (popped || _busy) return;
      if (_step == _Step.review) return _open(_count - 1);
      _at > 0 ? _open(_at - 1) : setState(() => _step = _Step.setup);
    },
    child: AnimatedSize(
      duration: Duration(milliseconds: stillness(context) ? 0 : 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: switch (_step) {
        _Step.setup => _setup(),
        _Step.swipe => _swipe(),
        _Step.review => _review(),
        _Step.done => _done(),
      },
    ),
  );

  Widget _setup() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHeader(
        "Today's session",
        sub: _count == 1
            ? _name(0)
            : '$_count athletes, one at a time. About two minutes.',
      ),
      Named(
        'How long was it?',
        child: GlidePills(
          options: [for (final d in _lengths) '$d min'],
          picked: _lengths.indexOf(_duration ?? 0),
          onPick: (i) => setState(() => _minutes.text = '${_lengths[i]}'),
        ),
      ),
      const SizedBox(height: 18),
      Named(
        'Or type the minutes',
        child: AppInput(
          controller: _minutes,
          hint: '90',
          keyboard: TextInputType.number,
          maxLength: 3,
          error: _duration == null ? 'Between 10 and 300' : null,
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: 24),
      AppButton(
        'Next',
        onTap: _duration == null ? null : () => _open(0),
        fill: Tw.indigo600,
        wide: true,
      ),
    ],
  );

  Widget _swipe() {
    final athlete = widget.athletes[_at];
    final e = _entries[_at];
    final first = Fmt.firstName(_name(_at));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              // A lane each while they still fit.
              child: _count <= 12
                  ? StepLanes(at: _at, of: _count)
                  : GrowBar(value: (_at + 1) / _count, colour: Tw.indigo500),
            ),
            const SizedBox(width: 14),
            Text('${_at + 1} of $_count', style: tx(13, Tw.gray500)),
            CloseX(onTap: () => Navigator.of(context).pop()),
          ],
        ),
        const SizedBox(height: 18),
        // Each athlete comes in from the side.
        TweenAnimationBuilder<double>(
          key: ValueKey(_at),
          tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          builder: (_, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(36 * (1 - t), 0),
              child: child,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: AthleteAvatar(athlete, size: 76)),
              const SizedBox(height: 14),
              Text(
                'How hard did $first work?',
                textAlign: TextAlign.center,
                style: tx(
                  21,
                  Tw.ink,
                  weight: bold,
                  tracking: tight,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  for (final (i, (label, sub, _, _, fill, icon))
                      in _efforts.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _Effort(
                        label,
                        sub,
                        icon,
                        on: !e.satOut && e.effort == i,
                        fill: fill,
                        onTap: () => setState(() {
                          e
                            ..effort = i
                            ..satOut = false;
                        }),
                      ),
                    ),
                  ],
                ],
              ),
              if (!e.satOut) ...[
                const SizedBox(height: 18),
                _Rating(
                  first,
                  e.rating,
                  onPick: (n) =>
                      setState(() => e.rating = e.rating == n ? null : n),
                ),
              ],
              const SizedBox(height: 14),
              AppButton(
                e.satOut ? 'Sat out today' : 'Sat out or injured',
                icon: e.satOut ? Icons.check_rounded : Icons.event_busy_rounded,
                selected: e.satOut,
                onTap: () => setState(() {
                  e
                    ..satOut = !e.satOut
                    ..effort = 1;
                }),
                fill: e.satOut ? Tw.rose500.withValues(alpha: .16) : Tw.gray850,
                colour: e.satOut ? Tw.rose400 : Tw.gray400,
                wide: true,
              ),
              const SizedBox(height: 14),
              if (_noting)
                AppInput(
                  controller: e.note,
                  hint: 'Anything you noticed about $first',
                  lines: 2,
                  autofocus: e.note.text.isEmpty,
                  capitals: TextCapitalization.sentences,
                )
              else
                Align(
                  child: AppButton(
                    'Add a note',
                    icon: Icons.edit_outlined,
                    onTap: () => setState(() => _noting = true),
                    colour: Tw.indigo400,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _pair(
          back: _at > 0 ? () => _open(_at - 1) : null,
          next: _at == _count - 1 ? 'Review' : 'Next',
          onNext: () => _at == _count - 1
              ? setState(() => _step = _Step.review)
              : _open(_at + 1),
        ),
      ],
    );
  }

  Widget _pair({
    VoidCallback? back,
    required String next,
    required VoidCallback? onNext,
    bool busy = false,
  }) => Row(
    children: [
      if (back != null) ...[
        Expanded(
          child: AppButton('Back', onTap: back, fill: Tw.gray850, wide: true),
        ),
        const SizedBox(width: 10),
      ],
      Expanded(
        flex: 2,
        child: AppButton(
          next,
          onTap: onNext,
          busy: busy,
          fill: Tw.indigo600,
          wide: true,
        ),
      ),
    ],
  );

  Widget _review() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHeader(
        'Look right?',
        sub: '${_duration ?? 0} minutes. Tap anyone to change them.',
      ),
      for (var i = 0; i < _count; i++) ...[
        if (i > 0) Divider(height: 1, color: Tw.gray700),
        _line(i),
      ],
      if (_error != null) ...[const SizedBox(height: 16), FormError(_error!)],
      const SizedBox(height: 22),
      _pair(
        back: _busy ? null : () => _open(_count - 1),
        next: _busy ? 'Saving' : 'Save session',
        onNext: _save,
        busy: _busy,
      ),
    ],
  );

  Widget _line(int i) {
    final e = _entries[i];
    final (label, _, _, _, fill, _) = _efforts[e.effort];
    final note = e.note.text.trim();
    return Semantics(
      button: true,
      hint: 'Change it',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _busy ? null : () => _open(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              AthleteAvatar(widget.athletes[i], size: 40),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_name(i), style: tx(15, Tw.ink, weight: semibold)),
                    if (note.isNotEmpty)
                      Text(
                        note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tx(13, Tw.gray500),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tag(
                e.satOut ? 'Sat out' : label,
                colour: e.satOut ? Tw.gray400 : fill,
                fill: e.satOut ? Tw.gray850 : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _done() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 34),
    child: Column(
      children: [
        const DrawnTick(size: 88),
        const SizedBox(height: 20),
        Text(
          'Session saved',
          style: tx(22, Tw.ink, weight: bold, tracking: tight),
        ),
        const SizedBox(height: 4),
        Text(
          '${_count == 1 ? 'Their score is' : '$_count scores are'} being worked out again.',
          textAlign: TextAlign.center,
          style: tx(15, Tw.gray400, height: 1.5),
        ),
      ],
    ),
  );
}

/// How well, not how hard. This is what the performance chart is made of.
class _Rating extends StatelessWidget {
  const _Rating(this.first, this.picked, {required this.onPick});

  final String first;
  final int? picked;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        'How well did $first do?',
        textAlign: TextAlign.center,
        style: tx(16, Tw.ink, weight: semibold, height: 1.3),
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var n = 1; n <= 5; n++)
            Semantics(
              button: true,
              selected: picked == n,
              label: '$n out of 5, ${ratingWords[n - 1]}',
              excludeSemantics: true,
              child: PressScale(
                scale: .9,
                haptic: HapticFeedback.selectionClick,
                onTap: () => onPick(n),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    n <= (picked ?? 0)
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 38,
                    color: n <= (picked ?? 0) ? Tw.amber500 : Tw.gray600,
                  ),
                ),
              ),
            ),
        ],
      ),
      Text(
        picked == null ? 'Optional' : ratingWords[picked! - 1],
        style: tx(13, Tw.gray500),
      ),
    ],
  );
}

class _Effort extends StatelessWidget {
  const _Effort(
    this.label,
    this.sub,
    this.icon, {
    required this.on,
    required this.fill,
    required this.onTap,
  });

  final String label;
  final String sub;
  final IconData icon;
  final bool on;
  final Color fill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: on,
    child: PressScale(
      scale: .95,
      haptic: HapticFeedback.selectionClick,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Duration(milliseconds: stillness(context) ? 0 : 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
        decoration: BoxDecoration(
          color: on ? fill : Tw.gray850,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          children: [
            Icon(icon, size: 30, color: on ? Colors.white : fill),
            const SizedBox(height: 8),
            FittedBox(
              child: Text(
                label,
                style: tx(15.5, on ? Colors.white : Tw.ink, weight: bold),
              ),
            ),
            Text(
              sub,
              style: tx(12.5, on ? const Color(0xE6FFFFFF) : Tw.gray500),
            ),
          ],
        ),
      ),
    ),
  );
}
