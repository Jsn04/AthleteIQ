import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/web/web_form.dart';
import '../../../../core/web/web_kit.dart';
import '../../../auth/application/auth_providers.dart';
import '../../../squad/application/squad_providers.dart';
import '../../data/gym_options.dart';

/// Logs one member's session, after which the pages behind it are up to date.
Future<void> showGymLog(BuildContext context, String member) =>
    showWebModal<void>(
      context,
      colour: Tw.gray900,
      builder: (_) => GymLog(member),
    );

const _purple = (Tw.purple500, Tw.purple300);
const _blue = (Tw.blue500, Tw.blue300);
const _green = (Tw.green500, Tw.green300);
const _amber = (Tw.amber500, Tw.amber300);
const _red = (Tw.red500, Tw.red300);

const _colours = {
  'Strength': _purple,
  'Cardio': _blue,
  'HIIT': _red,
  'Flexibility': _green,
  'Mobility': _amber,
  'Light': _green,
  'Moderate': _amber,
  'Intense': _red,
  'Lighter': _blue,
  'Same': _amber,
  'Heavier': _purple,
  'On Track': _green,
  'Progressing': _blue,
  'Needs Attention': _red,
};

class GymLog extends ConsumerStatefulWidget {
  const GymLog(this.member, {super.key});

  final String member;

  @override
  ConsumerState<GymLog> createState() => _GymLogState();
}

class _GymLogState extends ConsumerState<GymLog> {
  final _notes = TextEditingController();
  final _muscles = <String>{};
  final _types = {'Strength'};
  int _minutes = 60;
  String _intensity = 'Moderate';
  String _weight = 'Same';
  String _goal = 'On Track';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final notes = _notes.text.trim();
    try {
      await ref.read(squadRepositoryProvider).logGymSession(me.academyId, {
        'athlete_name': widget.member,
        'muscle_groups': _muscles.toList(),
        'workout_type': _types.join(', '),
        'session_duration': _minutes,
        'intensity': _intensity,
        'progression': _weight,
        'goal_progress': _goal,
        'notes': notes.isEmpty ? null : notes,
      });
      HapticFeedback.mediumImpact();
      // The list behind already shows the session when this closes.
      ref.invalidate(gymSessionsProvider);
      await ref.read(gymSessionsProvider.future).then((_) {}, onError: (_) {});
      if (mounted) Navigator.of(context).pop();
    } on ApiException {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not save the session. Check your connection and try again.';
        });
      }
    }
  }

  Widget _group(
    String title,
    Widget child, {
    bool must = false,
    String? aside,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: title.toUpperCase(),
            children: [
              if (must)
                TextSpan(
                  text: ' *',
                  style: tx(12, Tw.red400, weight: black),
                ),
              if (aside != null)
                TextSpan(
                  text: ' $aside',
                  style: tx(12, Tw.gray500, weight: bold),
                ),
            ],
          ),
          semanticsLabel: title,
          style: tx(12, Tw.gray400, weight: black, tracking: widest),
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  Widget _pills(
    List<String> options,
    Set<String> on,
    ValueChanged<String> tap, {
    (Color, Color)? colour,
    bool ticks = false,
  }) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in options)
        Pill(
          ticks && on.contains(o) ? '✓ $o' : o,
          on: on.contains(o),
          edge: (colour ?? _colours[o] ?? _purple).$1,
          colour: (colour ?? _colours[o] ?? _purple).$2,
          onTap: () => setState(() => tap(o)),
        ),
    ],
  );

  void _toggle(Set<String> set, String o) =>
      set.contains(o) ? set.remove(o) : set.add(o);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ModalHeader('Log Session', sub: widget.member, size: 20),
      _group(
        'Body Part Trained',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _pills(
              GymOptions.muscles,
              _muscles,
              (o) => _toggle(_muscles, o),
              colour: _blue,
            ),
            if (_muscles.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Select at least one', style: tx(10, Tw.gray500)),
              ),
          ],
        ),
        must: true,
      ),
      _group(
        'Workout Type',
        _pills(
          GymOptions.workouts,
          _types,
          (o) => _toggle(_types, o),
          ticks: true,
        ),
        must: true,
        aside: '· pick one or more',
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _group(
              'Duration',
              _pills(
                [for (final d in GymOptions.durations) '${d}m'],
                {'${_minutes}m'},
                (o) => _minutes = int.parse(o.substring(0, o.length - 1)),
                colour: _green,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _group(
              'Intensity',
              _pills(GymOptions.intensities, {
                _intensity,
              }, (o) => _intensity = o),
            ),
          ),
        ],
      ),
      _group(
        'Weight vs Last Session',
        _pills(GymOptions.progressions, {_weight}, (o) => _weight = o),
      ),
      _group(
        'Goal Progress',
        _pills(GymOptions.goals, {_goal}, (o) => _goal = o),
      ),
      _group(
        'Trainer Notes',
        WebInput(
          controller: _notes,
          hint: 'PB hit, form issue, injury flag, anything to remember...',
          lines: 2,
          fill: Tw.gray800,
          focus: Tw.purple500,
          capitals: TextCapitalization.sentences,
        ),
        aside: '(optional)',
      ),
      if (_error != null) ...[WebError(_error!), const SizedBox(height: 20)],
      WebButton(
        _busy ? 'Saving...' : 'Save Session ✓',
        onTap: _muscles.isEmpty || _types.isEmpty ? null : _save,
        busy: _busy,
        fill: Tw.purple600,
        size: 16,
        weight: black,
        wide: true,
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    ],
  );
}
