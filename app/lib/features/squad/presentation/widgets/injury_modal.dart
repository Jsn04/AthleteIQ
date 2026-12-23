import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/web/web_form.dart';
import '../../../../core/web/web_kit.dart';
import '../../../athlete/application/athlete_providers.dart';
import '../../../auth/application/auth_providers.dart';
import '../../application/squad_providers.dart';

Future<void> showInjuryLog(BuildContext context, String name) =>
    showWebModal<void>(
      context,
      colour: Tw.gray900,
      builder: (_) => _InjuryLog(name),
    );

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

  Widget _field(String label, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Label(label, weight: bold, tracking: 0),
      const SizedBox(height: 6),
      child,
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const ModalHeader('Log Injury', size: 18),
      Row(
        children: [
          Expanded(
            child: _field(
              'Body Part',
              WebSelect(
                value: _part,
                name: 'Body part',
                fill: Tw.gray800,
                border: Tw.gray700,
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
            child: _field(
              'Injury Type',
              WebSelect(
                value: _type,
                name: 'Injury type',
                fill: Tw.gray800,
                border: Tw.gray700,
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
      const SizedBox(height: 16),
      _field(
        'Severity',
        Row(
          children: [
            for (final (s, fill) in const [
              ('mild', Tw.emerald600),
              ('moderate', Tw.amber600),
              ('severe', Tw.rose600),
            ])
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: s == 'mild' ? 0 : 8),
                  child: Semantics(
                    selected: s == _severity,
                    child: WebButton(
                      s.toUpperCase(),
                      onTap: () => setState(() => _severity = s),
                      size: 11,
                      weight: black,
                      tracking: wider,
                      wide: true,
                      fill: s == _severity ? fill : Colors.transparent,
                      border: s == _severity ? fill : Tw.gray700,
                      colour: s == _severity ? Colors.white : Tw.gray500,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _field(
        'Date Occurred',
        FieldBox(
          text: Fmt.fullDate(_when),
          name: 'Date occurred',
          icon: Icons.calendar_today_rounded,
          onTap: _pickDay,
        ),
      ),
      const SizedBox(height: 16),
      _field(
        'Notes (optional)',
        WebInput(
          controller: _notes,
          hint: 'Happened during sprint drill...',
          lines: 2,
          fill: Tw.gray800,
          focus: Tw.rose500,
          capitals: TextCapitalization.sentences,
        ),
      ),
      const SizedBox(height: 16),
      if (_error != null) ...[WebError(_error!), const SizedBox(height: 16)],
      WebButton(
        _busy ? 'SAVING...' : 'LOG INJURY →',
        onTap: _save,
        busy: _busy,
        fill: Tw.rose600,
        weight: black,
        tracking: widest,
        wide: true,
        padding: const EdgeInsets.symmetric(vertical: 14),
      ),
    ],
  );
}
