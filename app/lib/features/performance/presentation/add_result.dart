import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/utils/format.dart';
import '../../auth/application/auth_providers.dart';
import '../application/performance_providers.dart';
import '../data/performance.dart';

typedef AddedResult = ({Object? id, String metric, String text});

/// Writes down something that was measured: a time, a weight, a distance.
/// [known] is what has been measured before, newest first.
Future<AddedResult?> showAddResult(
  BuildContext context,
  String name,
  List<Result> known,
) => showSheet<AddedResult>(context, builder: (_) => _AddResult(name, known));

class _AddResult extends ConsumerStatefulWidget {
  const _AddResult(this.name, this.known);

  final String name;
  final List<Result> known;

  @override
  ConsumerState<_AddResult> createState() => _AddResultState();
}

class _AddResultState extends ConsumerState<_AddResult> {
  late final _metric = TextEditingController(
    text: widget.known.firstOrNull?.metric,
  );
  final _value = TextEditingController();
  late String _unit = widget.known.firstOrNull?.unit ?? 'sec';
  bool _tried = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _metric.dispose();
    _value.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    if (me == null || _busy) return;
    final metric = _metric.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final value = parsedResult(_value.text, _unit);
    if (metric.isEmpty || value == null) {
      HapticFeedback.heavyImpact();
      setState(() => _tried = true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await ref
          .read(performanceRepositoryProvider)
          .add(
            me.academyId,
            name: widget.name,
            metric: metric,
            value: value,
            unit: _unit,
          );
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pop((
        id: id,
        metric: metric,
        text: '${shownResult(value, _unit)} for $metric',
      ));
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
      SheetHeader('Add a result', sub: 'For ${Fmt.firstName(widget.name)}'),
      if (widget.known.length > 1) ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in widget.known.take(6))
              Choice(
                r.metric,
                on: _metric.text.trim().toLowerCase() == r.metric.toLowerCase(),
                onTap: () => setState(() {
                  _metric.text = r.metric;
                  _unit = r.unit;
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
      AppInput(
        controller: _metric,
        label: 'What was measured',
        hint: '500 m, squat, long jump',
        maxLength: 40,
        capitals: TextCapitalization.sentences,
        action: TextInputAction.next,
        error: _tried && _metric.text.trim().isEmpty
            ? 'Say what was measured.'
            : null,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      AppInput(
        controller: _value,
        label: 'Result',
        hint: _unit == 'sec' ? '48.2 or 1:05.3' : '40',
        keyboard: _unit == 'sec'
            ? TextInputType.datetime
            : const TextInputType.numberWithOptions(decimal: true),
        maxLength: 10,
        error: _tried && parsedResult(_value.text, _unit) == null
            ? 'Enter a number.'
            : null,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _save(),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (key, label) in resultUnits)
            Choice(
              label,
              on: _unit == key,
              onTap: () => setState(() => _unit = key),
            ),
        ],
      ),
      if (_error != null) ...[const SizedBox(height: 14), FormError(_error!)],
      const SizedBox(height: 22),
      AppButton(
        _busy ? 'Saving' : 'Save result',
        onTap: _save,
        busy: _busy,
        fill: Tw.indigo600,
        wide: true,
      ),
    ],
  );
}
