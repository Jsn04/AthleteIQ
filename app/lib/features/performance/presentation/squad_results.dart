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

/// One thing measured for the whole squad: pick it once, then type
/// everybody's result in one list. Returns what to say once it is saved.
Future<String?> showSquadResults(
  BuildContext context,
  TeamPerformance all, {
  TeamLine? first,
}) => showSheet<String>(context, builder: (_) => _SquadResults(all, first));

class _SquadResults extends ConsumerStatefulWidget {
  const _SquadResults(this.all, this.first);

  final TeamPerformance all;
  final TeamLine? first;

  @override
  ConsumerState<_SquadResults> createState() => _SquadResultsState();
}

class _SquadResultsState extends ConsumerState<_SquadResults> {
  late final _metric = TextEditingController(
    text: widget.all.measured.firstOrNull?.metric,
  );
  late String _unit = widget.all.measured.firstOrNull?.unit ?? 'sec';

  /// Whoever was tapped comes first, then the alphabet.
  late final _people = [...widget.all.team]
    ..sort((a, b) {
      if (a == widget.first) return -1;
      if (b == widget.first) return 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  late final _typed = {for (final p in _people) p: TextEditingController()};
  bool _tried = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _metric.dispose();
    for (final c in _typed.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _wrong(TeamLine p) {
    final t = _typed[p]!.text;
    return t.trim().isNotEmpty && parsedResult(t, _unit) == null;
  }

  Future<void> _save() async {
    final me = ref.read(sessionProvider);
    if (me == null || _busy) return;
    final metric = _metric.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final wrong = _people.where(_wrong).toList();
    final results = {
      for (final p in _people) p.name: ?parsedResult(_typed[p]!.text, _unit),
    };
    final problem = metric.isEmpty
        ? 'Say what was measured.'
        : wrong.isNotEmpty
        ? 'Check ${wrong.map((p) => Fmt.firstName(p.name)).join(', ')}.'
        : results.isEmpty
        ? 'Enter at least one result.'
        : null;
    if (problem != null) {
      HapticFeedback.heavyImpact();
      setState(() {
        _tried = true;
        _error = problem;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(performanceRepositoryProvider)
          .addSquad(
            me.academyId,
            metric: metric,
            unit: _unit,
            results: results,
          );
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      Navigator.of(context).pop(
        'Saved $metric for ${results.length} ${results.length == 1 ? 'person' : 'people'}.',
      );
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
      const SheetHeader(
        'Time the squad',
        sub: "Leave anyone blank who wasn't there.",
      ),
      if (widget.all.measured.isNotEmpty) ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in widget.all.measured.take(6))
              Choice(
                m.metric,
                on: _metric.text.trim().toLowerCase() == m.metric.toLowerCase(),
                onTap: () => setState(() {
                  _metric.text = m.metric;
                  _unit = m.unit;
                }),
              ),
          ],
        ),
        const SizedBox(height: 14),
      ],
      AppInput(
        controller: _metric,
        label: 'What was measured',
        hint: '500 m, squat, long jump',
        maxLength: 40,
        capitals: TextCapitalization.sentences,
        onChanged: (_) => setState(() => _error = null),
      ),
      const SizedBox(height: 12),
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
      const SizedBox(height: 18),
      for (final p in _people)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  p.name,
                  style: tx(15.5, Tw.ink, weight: semibold, height: 1.3),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 138,
                child: Semantics(
                  label: 'Result for ${p.name}',
                  child: AppInput(
                    controller: _typed[p]!,
                    hint: _unit == 'sec' ? '48.2' : _unit,
                    keyboard: _unit == 'sec'
                        ? TextInputType.datetime
                        : const TextInputType.numberWithOptions(decimal: true),
                    maxLength: 10,
                    action: TextInputAction.next,
                    error: _tried && _wrong(p) ? 'Not a number' : null,
                    onChanged: (_) => setState(() => _error = null),
                  ),
                ),
              ),
            ],
          ),
        ),
      if (_error != null) ...[const SizedBox(height: 6), FormError(_error!)],
      const SizedBox(height: 16),
      AppButton(
        _busy ? 'Saving' : 'Save results',
        onTap: _save,
        busy: _busy,
        fill: Tw.indigo600,
        wide: true,
      ),
    ],
  );
}
