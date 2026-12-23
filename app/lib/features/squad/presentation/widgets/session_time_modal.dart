import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/web/web_form.dart';
import '../../../../core/web/web_kit.dart';
import '../../../auth/application/auth_providers.dart';
import '../../../auth/data/training_window.dart';
import '../../application/squad_providers.dart';

/// Asks when the squad trains, so a session nobody logged can be chased.
Future<void> showSessionTime(BuildContext context) => showWebModal<void>(
  context,
  colour: Tw.gray900,
  builder: (_) => const _SessionTime(),
);

class _SessionTime extends ConsumerStatefulWidget {
  const _SessionTime();

  @override
  ConsumerState<_SessionTime> createState() => _SessionTimeState();
}

class _SessionTimeState extends ConsumerState<_SessionTime> {
  TimeOfDay _start = const TimeOfDay(hour: 17, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 19, minute: 0);
  bool _busy = false;
  bool _failed = false;

  Future<void> _pick(bool start) async {
    final got = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (got == null || !mounted) return;
    setState(() => start ? _start = got : _end = got);
  }

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref
          .read(squadRepositoryProvider)
          .saveSessionTime(me.academyId, TrainingWindow(_start, _end).body);
      ref.invalidate(sessionStatusProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Set Session Timing', style: tx(18, Colors.white, weight: black)),
      const SizedBox(height: 4),
      Text(
        "We'll remind you to log sessions if you forget.",
        style: tx(12, Tw.gray500),
      ),
      const SizedBox(height: 20),
      Row(
        children: [
          for (final start in const [true, false]) ...[
            if (!start) const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Label(start ? 'Start Time' : 'End Time', weight: bold),
                  const SizedBox(height: 8),
                  FieldBox(
                    text: (start ? _start : _end).format(context),
                    name: start ? 'Start time' : 'End time',
                    icon: Icons.schedule_rounded,
                    onTap: () => _pick(start),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      if (_failed)
        const Padding(
          padding: EdgeInsets.only(top: 16),
          child: WebError("That didn't save. Check your connection."),
        ),
      const SizedBox(height: 20),
      WebButton(
        _busy ? 'SAVING...' : 'SAVE SESSION TIME',
        onTap: _save,
        busy: _busy,
        fill: Tw.indigo600,
        size: 14,
        weight: black,
        tracking: wider,
        wide: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      const SizedBox(height: 4),
      WebButton(
        'Skip for now',
        onTap: () => Navigator.of(context).pop(),
        colour: Tw.gray500,
        wide: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
    ],
  );
}
