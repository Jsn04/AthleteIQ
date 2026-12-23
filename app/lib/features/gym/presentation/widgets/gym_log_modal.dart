import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/live_motion.dart';
import '../../../auth/application/auth_providers.dart';
import '../../../squad/application/squad_providers.dart';
import '../../data/gym_options.dart';

/// Logs one member's session, after which the pages behind it are up to date.
Future<void> showGymLog(BuildContext context, String member) =>
    showSheet<void>(context, builder: (_) => GymLog(member));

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

  Widget _one(
    String title,
    List<String> options,
    String on,
    ValueChanged<String> tap, {
    Color colour = Tw.indigo600,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Named(
      title,
      child: GlidePills(
        options: options,
        picked: options.indexOf(on),
        onPick: (i) => setState(() => tap(options[i])),
        colour: colour,
      ),
    ),
  );

  Widget _many(String title, List<String> options, Set<String> on) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Named(
      title,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            Choice(
              o,
              on: on.contains(o),
              onTap: () =>
                  setState(() => on.contains(o) ? on.remove(o) : on.add(o)),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHeader('Log a session', sub: widget.member),
      _many('What did they train?', GymOptions.muscles, _muscles),
      _many('Type of workout', GymOptions.workouts, _types),
      _one(
        'How long',
        [for (final d in GymOptions.durations) '$d min'],
        '$_minutes min',
        (o) => _minutes = int.parse(o.split(' ').first),
      ),
      _one(
        'How hard',
        GymOptions.intensities,
        _intensity,
        (o) => _intensity = o,
        colour: switch (_intensity) {
          'Light' => Tw.emerald600,
          'Moderate' => Tw.amber600,
          _ => Tw.rose600,
        },
      ),
      _one(
        'Weight against last time',
        GymOptions.progressions,
        _weight,
        (o) => _weight = o,
      ),
      _one('Towards their goal', GymOptions.goals, _goal, (o) => _goal = o),
      Named(
        'Notes',
        optional: true,
        child: AppInput(
          controller: _notes,
          hint: 'A personal best, form to fix, anything to remember',
          lines: 2,
          capitals: TextCapitalization.sentences,
        ),
      ),
      const SizedBox(height: 22),
      if (_error != null) ...[FormError(_error!), const SizedBox(height: 16)],
      AppButton(
        _muscles.isEmpty ? 'Pick what they trained' : 'Save session',
        onTap: _muscles.isEmpty || _types.isEmpty ? null : _save,
        busy: _busy,
        fill: Tw.indigo600,
        wide: true,
      ),
    ],
  );
}
