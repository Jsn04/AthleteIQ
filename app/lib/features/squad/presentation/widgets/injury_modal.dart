import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/live_motion.dart';
import '../../../athlete/application/athlete_providers.dart';
import '../../../auth/application/auth_providers.dart';
import '../../application/squad_providers.dart';

Future<void> showInjuryLog(BuildContext context, String name) =>
    showSheet<void>(context, builder: (_) => _InjuryLog(name));

class _InjuryLog extends ConsumerStatefulWidget {
  const _InjuryLog(this.name);

  final String name;

  @override
  ConsumerState<_InjuryLog> createState() => _InjuryLogState();
}

class _InjuryLogState extends ConsumerState<_InjuryLog> {
  final _notes = TextEditingController();
  String _part = 'Knee';
  String _type = 'Sprain';
  static const _levels = ['mild', 'moderate', 'severe'];
  String _severity = 'mild';
  DateTime _when = DateTime.now();
  bool _busy = false;
  String? _error;

  String get _iso => _when.toIso8601String().substring(0, 10);

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final got = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime.now().subtract(const Duration(days: 365 * 5)),
      lastDate: DateTime.now(),
    );
    if (got != null && mounted) setState(() => _when = got);
  }

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(squadRepositoryProvider).logInjury(
        me.academyId,
        widget.name,
        {
          'body_part': _part,
          'injury_type': _type,
          'severity': _severity,
          'date_occurred': _iso,
          'notes': _notes.text.trim(),
          'status': 'active',
        },
      );
      ref.invalidate(injuriesProvider(widget.name));
      if (mounted) Navigator.of(context).pop();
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHeader('Log an injury', sub: widget.name),
      Row(
        children: [
          Expanded(
            child: Named(
              'Where',
              child: AppSelect(
                value: _part,
                name: 'Body part',
                options: const [
                  'Knee',
                  'Ankle',
                  'Shoulder',
                  'Hamstring',
                  'Back',
                  'Groin',
                  'Wrist',
                  'Other',
                ],
                label: (s) => s,
                onChanged: (s) => setState(() => _part = s),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Named(
              'What',
              child: AppSelect(
                value: _type,
                name: 'Injury type',
                options: const [
                  'Sprain',
                  'Strain',
                  'Fracture',
                  'Bruise',
                  'Overuse',
                  'Other',
                ],
                label: (s) => s,
                onChanged: (s) => setState(() => _type = s),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Named(
        'How bad',
        child: GlidePills(
          options: const ['Mild', 'Moderate', 'Severe'],
          picked: _levels.indexOf(_severity),
          onPick: (i) => setState(() => _severity = _levels[i]),
          colour: switch (_severity) {
            'mild' => Tw.emerald600,
            'moderate' => Tw.amber600,
            _ => Tw.rose600,
          },
        ),
      ),
      const SizedBox(height: 18),
      Named(
        'When',
        child: FieldBox(
          text: Fmt.fullDate(_when),
          name: 'Date it happened',
          icon: Icons.calendar_today_rounded,
          onTap: _pickDay,
        ),
      ),
      const SizedBox(height: 18),
      Named(
        'Notes',
        optional: true,
        child: AppInput(
          controller: _notes,
          hint: 'How it happened',
          lines: 2,
          focus: Tw.rose500,
          capitals: TextCapitalization.sentences,
        ),
      ),
      const SizedBox(height: 22),
      if (_error != null) ...[FormError(_error!), const SizedBox(height: 16)],
      AppButton(
        'Save injury',
        onTap: _save,
        busy: _busy,
        fill: Tw.rose600,
        wide: true,
      ),
    ],
  );
}
