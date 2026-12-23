import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/format.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';
import '../../squad/presentation/widgets/athlete_parts.dart';

/// Logs today's session for everybody marked present, one athlete at a time.
Future<void> showBulkLog(BuildContext context, List<Json> athletes) =>
    showWebModal<void>(
      context,
      colour: Tw.gray900,
      padding: EdgeInsets.zero,
      builder: (_) => BulkLog(athletes),
    );

const _efforts = [
  ('Light', 'Easy session', 'Low', 4, Tw.teal500, Tw.teal400),
  ('Medium', 'Normal session', 'Medium', 6, Tw.amber500, Tw.amber400),
  ('Heavy', 'Pushed hard', 'High', 8, Tw.rose500, Tw.rose400),
];

/// What the coach said about one athlete's session.
class EffortEntry {
  int effort = 1;
  bool satOut = false;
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
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 14, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Log Today's Session",
                      style: tx(16, Colors.white, weight: black),
                    ),
                    Text(switch (_step) {
                      _Step.setup => 'Set session details',
                      _Step.swipe => '$_count athletes · swipe through each',
                      _Step.review => 'Check before saving',
                      _Step.done => 'All saved!',
                    }, style: tx(12, Tw.gray500)),
                  ],
                ),
              ),
              if (_step != _Step.done)
                CloseX(onTap: () => Navigator.of(context).pop()),
            ],
          ),
        ),
        const Divider(height: 1, color: Tw.gray800),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: switch (_step) {
              _Step.setup => _setup(),
              _Step.swipe => _swipe(),
              _Step.review => _review(),
              _Step.done => _done(),
            },
          ),
        ),
      ],
    ),
  );

  Widget _setup() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Label(
        "How long was today's session?",
        size: 12,
        colour: Tw.gray400,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          for (final d in const [45, 60, 90, 120]) ...[
            if (d > 45) const SizedBox(width: 8),
            Expanded(
              child: WebButton(
                '${d}m',
                onTap: () => setState(() => _minutes.text = '$d'),
                size: 14,
                weight: black,
                fill: _duration == d
                    ? Tw.purple500.withValues(alpha: .1)
                    : Colors.transparent,
                border: _duration == d ? Tw.purple500 : Tw.gray700,
                colour: _duration == d ? Tw.purple300 : Tw.gray500,
                wide: true,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Text('Custom:', style: tx(12, Tw.gray500)),
          const SizedBox(width: 12),
          SizedBox(
            width: 96,
            child: WebInput(
              controller: _minutes,
              hint: '90',
              keyboard: TextInputType.number,
              maxLength: 3,
              fill: Tw.gray800,
              focus: Tw.purple500,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            _duration == null ? '10 to 300 minutes' : 'minutes',
            style: tx(12, _duration == null ? Tw.rose400 : Tw.gray500),
          ),
        ],
      ),
      const SizedBox(height: 20),
      WebCard.inset(
        colour: Tw.gray800.withValues(alpha: .6),
        border: Tw.gray700,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text.rich(
          TextSpan(
            text: "You'll go through each athlete one by one and pick their effort level. Takes about ",
            children: [
              TextSpan(
                text: '2–3 minutes',
                style: tx(12, Colors.white, weight: bold),
              ),
              TextSpan(text: ' for $_count athletes.'),
            ],
          ),
          style: tx(12, Tw.gray400, height: relaxed),
        ),
      ),
      const SizedBox(height: 20),
      WebButton(
        'Start logging  →',
        onTap: _duration == null ? null : () => _open(0),
        fill: Tw.purple600,
        size: 16,
        weight: black,
        wide: true,
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    ],
  );

  Widget _swipe() {
    final athlete = widget.athletes[_at];
    final e = _entries[_at];
    final first = Fmt.firstName(_name(_at));
    return Column(
      key: ValueKey(_at),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Label('Athlete ${_at + 1} of $_count', size: 12, weight: bold),
            const SizedBox(width: 16),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  children: [
                    for (var i = 0; i < _count; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(left: 6),
                        width: i == _at ? 16 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: i < _at
                              ? Tw.teal500
                              : i == _at
                              ? Tw.purple500
                              : Tw.gray700,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Initial(_name(_at), size: 56, radius: 16, font: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_name(_at), style: tx(20, Colors.white, weight: black)),
                  Text(
                    '${athlete['sport'] ?? ''}${athlete['age'] == null ? '' : ' · Age ${athlete['age']}'}'
                        .toUpperCase(),
                    style: tx(12, Tw.gray500, weight: bold),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'How hard did $first work today?',
          style: tx(14, Tw.gray300, weight: bold),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final (i, (label, sub, _, _, fill, ink)) in _efforts.indexed)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 12),
                  child: _Effort(
                    label,
                    sub,
                    on: !e.satOut && e.effort == i,
                    fill: fill,
                    ink: ink,
                    onTap: () => setState(() {
                      e
                        ..effort = i
                        ..satOut = false;
                    }),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        WebButton(
          e.satOut
              ? '✕ Marked as sat out / injured'
              : 'Sat out or injured today',
          onTap: () => setState(() {
            e
              ..satOut = !e.satOut
              ..effort = 1;
          }),
          size: 14,
          wide: true,
          fill: e.satOut
              ? Tw.red500.withValues(alpha: .1)
              : Tw.gray800.withValues(alpha: .6),
          border: e.satOut ? Tw.red500 : Tw.gray700,
          colour: e.satOut ? Tw.red400 : Tw.gray500,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        const SizedBox(height: 12),
        if (_noting)
          WebInput(
            controller: e.note,
            hint: 'Any observation about $first today...',
            lines: 2,
            focus: Tw.purple500,
            autofocus: e.note.text.isEmpty,
            capitals: TextCapitalization.sentences,
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: WebButton(
              '+ ADD A NOTE (OPTIONAL)',
              onTap: () => setState(() => _noting = true),
              colour: Tw.gray500,
              tracking: widest,
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
          ),
        const SizedBox(height: 16),
        _pair(
          back: _at > 0 ? ('← Back', () => _open(_at - 1)) : null,
          next: _at == _count - 1 ? 'Review all →' : 'Next athlete →',
          onNext: () => _at == _count - 1
              ? setState(() => _step = _Step.review)
              : _open(_at + 1),
        ),
      ],
    );
  }

  Widget _pair({
    (String, VoidCallback)? back,
    required String next,
    required VoidCallback? onNext,
    Color fill = Tw.purple600,
    bool busy = false,
  }) => Row(
    children: [
      if (back case final b?) ...[
        Expanded(
          child: WebButton(
            b.$1,
            onTap: b.$2,
            size: 14,
            border: Tw.gray700,
            colour: Tw.gray400,
            wide: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: WebButton(
          next,
          onTap: onNext,
          busy: busy,
          size: 14,
          weight: black,
          fill: fill,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    ],
  );

  Widget _review() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Label(
        'Review — $_count athletes',
        size: 12,
        weight: bold,
        colour: Tw.gray400,
      ),
      const SizedBox(height: 16),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 288),
        child: ListView.separated(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: _count,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, i) => _line(i),
        ),
      ),
      if (_error != null) ...[const SizedBox(height: 16), WebError(_error!)],
      const SizedBox(height: 20),
      _pair(
        back: ('← Go back', () => _open(_count - 1)),
        next: _busy ? 'Saving...' : 'Save all $_count athletes',
        onNext: _save,
        busy: _busy,
        fill: Tw.teal600,
      ),
    ],
  );

  Widget _line(int i) {
    final e = _entries[i];
    final (_, _, intensity, _, _, ink) = _efforts[e.effort];
    final note = e.note.text.trim();
    return WebCard(
      radius: 12,
      padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
      child: Row(
        children: [
          Initial(_name(i), size: 32, radius: 8, font: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_name(i), style: tx(14, Colors.white, weight: bold)),
                if (note.isNotEmpty)
                  Text(
                    note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tx(12, Tw.gray500),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tag(
            e.satOut ? 'Sat out' : intensity,
            colour: e.satOut ? Tw.red400 : ink,
            radius: 8,
            size: 12,
            tracking: 0,
            upper: false,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
          WebButton(
            'Edit',
            onTap: _busy ? null : () => _open(i),
            colour: Tw.gray400,
            weight: FontWeight.w400,
            padding: const EdgeInsets.all(10),
          ),
        ],
      ),
    );
  }

  Widget _done() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Column(
      children: [
        Text('✅', style: tx(48, Colors.white, height: 1)),
        const SizedBox(height: 16),
        Text('All logged!', style: tx(20, Colors.white, weight: black)),
        const SizedBox(height: 4),
        Text(
          '$_count athletes saved · AI is updating now',
          textAlign: TextAlign.center,
          style: tx(14, Tw.gray400),
        ),
      ],
    ),
  );
}

class _Effort extends StatelessWidget {
  const _Effort(
    this.label,
    this.sub, {
    required this.on,
    required this.fill,
    required this.ink,
    required this.onTap,
  });

  final String label;
  final String sub;
  final bool on;
  final Color fill;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: on,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 84,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: on
              ? fill.withValues(alpha: .1)
              : Tw.gray800.withValues(alpha: .6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? fill : Tw.gray700, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              child: Text(
                label,
                style: tx(16, on ? ink : Tw.gray400, weight: black),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: tx(
                12,
                (on ? ink : Tw.gray400).withValues(alpha: .75),
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
