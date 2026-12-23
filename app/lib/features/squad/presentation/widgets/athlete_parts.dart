import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/widgets/motion.dart' show PressScale, stillness;
import '../../application/squad_providers.dart';

/// What a coach sees about one athlete, whichever page it is on.

/// Today's four answers as four short bars, or a word that there are none.
class TodayAnswers extends StatelessWidget {
  const TodayAnswers(this.checkin, {super.key, required this.name});

  final Json? checkin;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = checkin;
    if (c == null) {
      return Row(
        children: [
          Icon(Icons.schedule_rounded, size: 17, color: Tw.gray500),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Waiting for ${Fmt.firstName(name)} to check in',
              style: tx(13.5, Tw.gray500, height: 1.4),
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        for (final (i, m) in Metric.all.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              label: '${m.label} ${c[m.key] ?? 'not given'}',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${c[m.key] ?? '–'}', style: score(22, Tw.ink)),
                        const SizedBox(width: 5),
                        Text(m.label, style: tx(12, Tw.gray500, height: 1.3)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  GrowBar(
                    value: ((c[m.key] as num?) ?? 0) / 10,
                    colour: m.track,
                    height: 5,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Signals pulled from what the athlete wrote in their check-in note. For the
/// coach only: athletes who know their words are read stop writing honestly.
class NoteSignals extends StatelessWidget {
  const NoteSignals(this.analysis, {super.key});

  final Object? analysis;

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    if (a is! Map) return const SizedBox.shrink();
    final injury = a['injury_flag'] == true;
    final mental = a['mental_load_flag'] == true;
    final pills = [
      if (injury) ('${a['injury_detail'] ?? 'Possible injury'}', Tw.rose400),
      if (mental) ('${a['mental_load_detail'] ?? 'Under stress'}', Tw.amber400),
      if (a['mismatch'] == true)
        ('${a['mismatch_detail'] ?? 'Words and ratings differ'}', Tw.orange400),
      if (a['sentiment'] == 'negative' && !injury && !mental)
        ('Negative tone', Tw.rose400),
      if (a['motivation'] == 'low') ('Low motivation', Tw.gray400),
    ];
    if (pills.isEmpty) return const SizedBox.shrink();
    final summary = Fmt.prose(a['summary']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard.inset(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Label('From their note'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (text, colour) in pills) Tag(text, colour: colour),
              ],
            ),
            if (summary.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(summary, style: tx(13, Tw.gray400, height: 1.5)),
              ),
          ],
        ),
      ),
    );
  }
}

/// A fact about a session, in a pill.
class SmallTag extends StatelessWidget {
  const SmallTag(this.text, this.colour, {super.key, this.plain = false});

  final String text;
  final Color colour;

  /// Grey behind, whatever the text colour.
  final bool plain;

  @override
  Widget build(BuildContext context) =>
      Tag(text, colour: colour, fill: plain ? Tw.gray850 : null);
}

/// Present or absent, marked with one tap.
class AttendanceRow extends ConsumerStatefulWidget {
  const AttendanceRow(this.name, {super.key});

  final String name;

  @override
  ConsumerState<AttendanceRow> createState() => _AttendanceRowState();
}

class _AttendanceRowState extends ConsumerState<AttendanceRow> {
  /// Shown at once, before the server has answered.
  String? _saving;
  bool _failed = false;

  Future<void> _mark(String status) async {
    if (_saving != null) return;
    setState(() {
      _saving = status;
      _failed = false;
    });
    try {
      await ref.read(attendanceProvider.notifier).mark(widget.name, status);
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _saving = null);
  }

  @override
  Widget build(BuildContext context) {
    final status =
        _saving ??
        ref.watch(
          attendanceProvider.select((a) => a.value?[norm(widget.name)]),
        );
    return GestureDetector(
      // A miss beside a small button should not open the athlete's page.
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _button(
                  'Present',
                  'present',
                  Icons.check_rounded,
                  status,
                  Tw.emerald600,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _button(
                  'Absent',
                  'absent',
                  Icons.close_rounded,
                  status,
                  Tw.rose600,
                ),
              ),
            ],
          ),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'That did not save. Try again.',
                style: tx(12.5, Tw.rose400),
              ),
            ),
        ],
      ),
    );
  }

  Widget _button(
    String label,
    String value,
    IconData icon,
    String? status,
    Color fill,
  ) {
    final on = status == value;
    final ink = on ? Colors.white : Tw.gray400;
    return Semantics(
      container: true,
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      onTap: () => _mark(value),
      child: PressScale(
        scale: .96,
        haptic: HapticFeedback.lightImpact,
        onTap: () => _mark(value),
        child: AnimatedContainer(
          duration: Duration(milliseconds: stillness(context) ? 0 : 240),
          curve: Curves.easeOutCubic,
          height: 42,
          decoration: BoxDecoration(
            color: on ? fill : Tw.gray850,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: ink),
              const SizedBox(width: 6),
              Text(label, style: tx(14, ink, weight: semibold, height: 1.2)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A short progress bar with a count after it.
class ShortBar extends StatelessWidget {
  const ShortBar(this.value, {super.key, required this.width});

  final double value;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: GrowBar(value: value.clamp(0, .95), colour: Tw.indigo500),
  );
}
