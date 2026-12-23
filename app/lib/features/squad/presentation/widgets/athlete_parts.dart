import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/format.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/web/web_kit.dart';
import '../../application/squad_providers.dart';

/// What a coach sees about one athlete, whichever page it is on.

const answers = [
  ('Energy', 'energy', Tw.blue500, Tw.blue400),
  ('Sleep', 'sleep', Tw.indigo500, Tw.indigo400),
  ('Soreness', 'soreness', Tw.rose500, Tw.rose400),
  ('Mood', 'mood', Tw.amber500, Tw.amber400),
];

/// The first letter of a name in a tinted square.
class Initial extends StatelessWidget {
  const Initial(
    this.name, {
    super.key,
    this.colour = Tw.blue500,
    this.ink = Tw.blue400,
    this.size = 40,
    this.radius = 12,
    this.font = 18,
    this.strength = .1,
  });

  final String name;
  final Color colour;
  final Color ink;
  final double size;
  final double radius;
  final double font;
  final double strength;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colour.withValues(alpha: strength),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: colour.withValues(alpha: strength + .1)),
      ),
      child: Text(
        name.isEmpty ? '?' : name[0].toUpperCase(),
        style: tx(font, ink, weight: black, height: 1),
      ),
    ),
  );
}

/// Today's four answers, or a nudge that there are none.
class TodayAnswers extends StatelessWidget {
  const TodayAnswers(this.checkin, {super.key, required this.name});

  final Json? checkin;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = checkin;
    if (c == null) {
      return WebCard.inset(
        dashed: true,
        border: Tw.gray700,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Text('⏳', style: tx(16, Tw.gray600)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'No check-in today — remind ${Fmt.firstName(name)}.',
                style: tx(12, Tw.gray500),
              ),
            ),
          ],
        ),
      );
    }
    return PairGrid(
      gap: 12,
      children: [
        for (final (label, key, fill, _) in answers)
          WebCard.inset(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Label(label, weight: bold, tracking: 0)),
                    Text(
                      c[key] == null ? '—' : '${c[key]}/10',
                      style: tx(10, Tw.gray400, weight: bold),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                GrowBar(value: ((c[key] as num?) ?? 0) / 10, colour: fill),
              ],
            ),
          ),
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
      if (injury) ('🚩 ${a['injury_detail'] ?? ''}', Tw.rose400),
      if (mental) ('😟 ${a['mental_load_detail'] ?? ''}', Tw.amber400),
      if (a['mismatch'] == true)
        ('⚠️ ${a['mismatch_detail'] ?? ''}', Tw.orange400),
      if (a['sentiment'] == 'negative' && !injury && !mental)
        ('Negative tone', Tw.rose400),
      if (a['motivation'] == 'low') ('Low motivation', Tw.gray400),
    ];
    if (pills.isEmpty) return const SizedBox.shrink();
    final summary = Fmt.prose(a['summary']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: WebCard.inset(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Label('From their note'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (text, colour) in pills) SmallTag(text, colour),
              ],
            ),
            if (summary.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  summary,
                  style: tx(12, Tw.gray400, height: relaxed),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// `text-[10px] font-bold px-2 py-0.5 rounded-lg`.
class SmallTag extends StatelessWidget {
  const SmallTag(this.text, this.colour, {super.key, this.plain = false});

  final String text;
  final Color colour;

  /// Grey behind, whatever the text colour.
  final bool plain;

  @override
  Widget build(BuildContext context) => Tag(
    text,
    colour: colour,
    fill: plain ? Tw.gray900 : null,
    border: plain ? Tw.gray700 : null,
    radius: 8,
    upper: false,
    tracking: 0,
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
  );
}

/// Present or absent, marked with one tap.
class AttendanceRow extends ConsumerStatefulWidget {
  const AttendanceRow(this.name, {super.key});

  final String name;

  @override
  ConsumerState<AttendanceRow> createState() => _AttendanceRowState();
}

class _AttendanceRowState extends ConsumerState<AttendanceRow> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _mark(String status) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await ref.read(attendanceProvider.notifier).mark(widget.name, status);
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(
      attendanceProvider.select((a) => a.value?[norm(widget.name)]),
    );
    final here = status == 'present';
    return GestureDetector(
      // A miss beside a small button should not open the athlete's page.
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Label('Attendance:', weight: bold),
          _button('✓ Present', 'present', status, Tw.emerald500, Tw.emerald400),
          _button('✗ Absent', 'absent', status, Tw.rose500, Tw.rose400),
          if (_saving)
            Text('saving...', style: tx(10, Tw.gray500))
          else if (_failed)
            Text('not saved, try again', style: tx(10, Tw.rose400))
          else if (here || status == 'absent')
            Label(
              here ? '✓ Marked Present' : '✗ Marked Absent',
              colour: here ? Tw.emerald400 : Tw.rose400,
            ),
        ],
      ),
    );
  }

  /// The pill is as small as the site's; the part that takes the tap is not.
  Widget _button(
    String label,
    String value,
    String? status,
    Color fill,
    Color ink,
  ) {
    final on = status == value;
    return Semantics(
      container: true,
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _mark(value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: on ? fill.withValues(alpha: .2) : null,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: on ? fill.withValues(alpha: .4) : Tw.gray700,
              ),
            ),
            child: Text(
              label,
              style: tx(10, on ? ink : Tw.gray500, weight: black),
            ),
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
    child: GrowBar(
      value: value.clamp(0, .95),
      colour: Tw.indigo500,
      track: Tw.gray700,
    ),
  );
}
