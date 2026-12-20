import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/controls.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../auth/application/auth_providers.dart';
import '../../application/gym_providers.dart';
import '../../data/gym_session.dart';
import 'choice_pills.dart';

/// Record a session against one member.
///
/// Same fields and the same option sets as the website's gym log, because
/// both write the same row. See GymRepository.logSession.
Future<bool?> showLogSessionSheet(BuildContext context, String memberName) =>
    showAppSheet<bool>(
      context,
      title: 'Log session',
      child: _LogSessionForm(memberName: memberName),
    );

class _LogSessionForm extends ConsumerStatefulWidget {
  const _LogSessionForm({required this.memberName});

  final String memberName;

  @override
  ConsumerState<_LogSessionForm> createState() => _LogSessionFormState();
}

class _LogSessionFormState extends ConsumerState<_LogSessionForm> {
  final _notes = TextEditingController();

  Set<String> _muscles = {'Chest'};
  Set<String> _workouts = {'Strength'};
  int _duration = 60;
  String _intensity = 'Moderate';
  String _progression = 'Same';
  String _goal = 'On Track';

  bool _busy = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(gymRepositoryProvider)
          .logSession(
            academyId: session.academyId,
            memberName: widget.memberName,
            muscleGroups: _muscles.toList(),
            workoutTypes: _workouts.toList(),
            durationMinutes: _duration,
            intensity: _intensity,
            progression: _progression,
            goalProgress: _goal,
            notes: _notes.text,
          );
      // Pull the new session in before closing, so the trainer lands back
      // on a list that already shows what they just logged.
      ref.invalidate(gymSessionsProvider);
      await ref.read(gymSessionsProvider.future);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        widget.memberName,
        style: AppType.body(13, color: AppColors.inkMuted),
      ),
      const SizedBox(height: 18),

      ChoicePills(
        label: 'Muscle groups',
        options: GymOptions.muscles,
        selected: _muscles,
        multi: true,
        onChanged: (v) => setState(() => _muscles = v),
      ),
      const SizedBox(height: 18),

      ChoicePills(
        label: 'Workout type',
        options: GymOptions.workouts,
        selected: _workouts,
        multi: true,
        onChanged: (v) => setState(() => _workouts = v),
      ),
      const SizedBox(height: 18),

      ChoicePills(
        label: 'Duration',
        options: [for (final d in GymOptions.durations) '$d min'],
        selected: {'$_duration min'},
        onChanged: (v) => setState(
          () => _duration = int.tryParse(v.first.split(' ').first) ?? _duration,
        ),
      ),
      const SizedBox(height: 18),

      ChoicePills(
        label: 'Intensity',
        options: GymOptions.intensities,
        selected: {_intensity},
        onChanged: (v) => setState(() => _intensity = v.first),
      ),
      const SizedBox(height: 18),

      ChoicePills(
        label: 'Load vs last time',
        options: GymOptions.progressions,
        selected: {_progression},
        onChanged: (v) => setState(() => _progression = v.first),
      ),
      const SizedBox(height: 18),

      ChoicePills(
        label: 'Goal progress',
        options: GymOptions.goals,
        selected: {_goal},
        onChanged: (v) => setState(() => _goal = v.first),
      ),
      const SizedBox(height: 18),

      LabelledField(
        label: 'Notes',
        hint: 'Anything worth remembering next session',
        controller: _notes,
        maxLines: 3,
      ),
      const SizedBox(height: 20),

      PrimaryButton(label: 'Save session', busy: _busy, onTap: _save),
    ],
  );
}
