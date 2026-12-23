import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/whatsapp.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/athlete_providers.dart';
import 'widgets/athlete_cards.dart' show capital;

/// The weekly report, over whichever page it was opened from. A coach can
/// add a note and send it to the parent; a parent only reads it.
Future<void> showWeeklyReport(BuildContext context, String name) =>
    showGeneralDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .9),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, t, _, child) =>
          FadeTransition(opacity: t, child: child),
      pageBuilder: (_, _, _) => WeeklyReport(name: name),
    );

const _green = Color(0xFF1D9E75);
const _amber = Color(0xFFEF9F27);
const _red = Color(0xFFE24B4A);
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

DateTime? _date(Object? v) => DateTime.tryParse('${v ?? ''}');
String _on(Object? v, String pattern) {
  final d = _date(v);
  return d == null ? '—' : DateFormat(pattern).format(d);
}

String loadWord(num acwr) => switch (acwr) {
  0 => 'Not enough data yet',
  > 1.5 => 'Too much — rest needed',
  > 1.3 => 'Getting high — ease off',
  < 0.8 => 'Too little — increase load',
  _ => 'Just right',
};

class WeeklyReport extends ConsumerStatefulWidget {
  const WeeklyReport({super.key, required this.name});

  final String name;

  @override
  ConsumerState<WeeklyReport> createState() => _WeeklyReportState();
}

class _WeeklyReportState extends ConsumerState<WeeklyReport> {
  final _sheet = GlobalKey();
  final _note = TextEditingController();
  bool _noteLoaded = false;
  bool _saving = false;
  bool _saved = false;
  bool _printing = false;
  bool _copied = false;
  String? _link;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(weeklyReportProvider(widget.name));
    return report.when(
      skipLoadingOnRefresh: true,
      loading: () => _centre([
        const SizedBox.square(
          dimension: 48,
          child: CircularProgressIndicator(strokeWidth: 4, color: Tw.blue600),
        ),
        const SizedBox(height: 16),
        Text('Loading report...', style: tx(18, Colors.white, weight: black)),
      ]),
      error: (_, _) => _failed(),
      data: (r) {
        if (r.isEmpty) return _failed();
        if (r['week_in_progress'] == true) return _inProgress(r);
        if (!_noteLoaded) {
          _noteLoaded = true;
          _note.text = '${r['coach_note'] ?? ''}';
          final link = '${r['pdf_url'] ?? ''}';
          if (link.isNotEmpty) _link = link;
        }
        return _report(r);
      },
    );
  }

  Widget _centre(List<Widget> children) => Material(
    type: MaterialType.transparency,
    child: Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );

  Widget _failed() => _centre([
    Text(
      'Could not load report. Please try again.',
      textAlign: TextAlign.center,
      style: tx(16, Tw.rose400, weight: black),
    ),
    const SizedBox(height: 16),
    WebButton(
      'Try Again',
      onTap: () => ref.invalidate(weeklyReportProvider(widget.name)),
      fill: Tw.indigo600,
      size: 14,
    ),
    const SizedBox(height: 4),
    WebButton(
      'Close',
      onTap: _close,
      colour: Tw.gray400,
      size: 14,
      weight: FontWeight.w400,
    ),
  ]);

  // ── before the weekend ────────────────────────────────────────────────

  Widget _inProgress(Json r) {
    final left = (r['days_remaining'] as num? ?? 0).toInt();
    Widget line(String label, Object? value, [Color c = Colors.white]) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: tx(12, Tw.gray500))),
              Text('${value ?? 0}', style: tx(14, c, weight: black)),
            ],
          ),
        );
    return _centre([
      Container(
        margin: const EdgeInsets.all(16),
        constraints: const BoxConstraints(maxWidth: 384),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Tw.gray900,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Tw.gray800),
        ),
        child: Column(
          children: [
            WebRing(
              value: (7 - left) / 7 * 100,
              colour: Tw.indigo600,
              size: 80,
              child: Text(
                '${7 - left}/7',
                style: tx(14, Colors.white, weight: black),
              ),
            ),
            const SizedBox(height: 24),
            Label(
              'Week of ${_on(r['week_start'], 'd MMM')}',
              size: 11,
              weight: bold,
            ),
            const SizedBox(height: 8),
            Text(
              'Week in Progress',
              style: tx(20, Colors.white, weight: black),
            ),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                text: 'The full report for ',
                children: [
                  TextSpan(
                    text: widget.name,
                    style: tx(14, Colors.white, weight: bold),
                  ),
                  const TextSpan(
                    text: ' will be generated once the week is complete.',
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: tx(14, Tw.gray400, height: relaxed),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Tw.gray800.withValues(alpha: .6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Tw.gray700),
              ),
              child: Column(
                children: [
                  line('Check-ins logged', r['checkins_so_far']),
                  line('Sessions logged', r['sessions_so_far']),
                  line('Days remaining', left, Tw.indigo400),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Tw.indigo500.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Tw.indigo500.withValues(alpha: .2)),
              ),
              child: Text.rich(
                TextSpan(
                  text: 'Come back on ',
                  children: [
                    TextSpan(
                      text: _on(r['week_end'], 'EEEE d MMMM'),
                      style: tx(12, Tw.indigo200, weight: black),
                    ),
                    const TextSpan(
                      text: ' for the full report — attendance, training load, injury signals, and next-week plan.',
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                style: tx(12, Tw.indigo300, weight: semibold, height: relaxed),
              ),
            ),
            const SizedBox(height: 24),
            WebButton(
              'Got it',
              onTap: _close,
              fill: Tw.gray800,
              size: 14,
              weight: black,
              wide: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ],
        ),
      ),
    ]);
  }

  // ── the report ────────────────────────────────────────────────────────

  Widget _report(Json r) {
    final me = ref.watch(sessionProvider);
    final coach = me?.isCoach ?? false;
    final phone = coach
        ? '${ref.watch(recordProvider(widget.name)).value?['parent_phone'] ?? ''}'
        : '';
    return Scaffold(
      backgroundColor: Tw.gray900,
      body: Column(
        children: [
          _bar(r, phone.trim()),
          Expanded(
            child: SingleChildScrollView(
              child: RepaintBoundary(
                key: _sheet,
                child: ColoredBox(
                  color: Tw.gray900,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
                    child: _body(r, coach, me?.staffWord ?? 'coach'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(Json r, String phone) => Container(
    padding: EdgeInsets.fromLTRB(
      16,
      12 + MediaQuery.viewPaddingOf(context).top,
      16,
      12,
    ),
    decoration: const BoxDecoration(
      color: Tw.gray950,
      border: Border(bottom: BorderSide(color: Tw.gray800)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${widget.name} — Weekly Report',
          style: tx(14, Colors.white, weight: black),
        ),
        Text(
          r['already_existed'] == true
              ? 'Generated on ${_on(r['generated_at'], 'EEEE d MMM')}'
              : 'Just generated',
          style: tx(10, Tw.gray500),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (phone.isNotEmpty)
              WebButton(
                '📲 Send to Parent',
                onTap: () => _whatsApp(r, phone),
                fill: Tw.green600,
                weight: black,
              ),
            WebButton(
              _printing ? '⏳ Generating...' : '⬇ PDF',
              onTap: _printing ? null : () => _pdf(r),
              fill: Tw.blue600,
              weight: black,
            ),
            if (_link != null)
              WebButton(
                _copied ? '✓ Copied!' : '🔗 Copy Link',
                onTap: _copy,
                fill: Tw.indigo600,
                weight: black,
              ),
            WebButton(
              '✕ Close',
              onTap: _close,
              fill: Tw.gray800,
              weight: black,
            ),
          ],
        ),
      ],
    ),
  );

  Widget _body(Json r, bool coach, String staff) {
    final avg = r['avg_readiness'] as num? ?? 0;
    final delta = r['delta'] as num? ?? 0;
    final acwr = r['acwr'] as num? ?? 0;
    final flags = (r['flags'] as List? ?? const []).whereType<Map>().toList();
    final hurt = (r['injuries'] as List? ?? const []).whereType<Map>().toList();
    final steps = (r['next_steps'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final told = (r['flag_descriptions'] as List? ?? const []);
    final alerts = flags.length + hurt.length;
    final loadColour = switch (acwr) {
      > 1.5 => Tw.rose400,
      > 1.3 => Tw.amber400,
      < 0.8 => Tw.amber400,
      _ => Tw.emerald400,
    };
    final verdict = delta >= 1
        ? Tw.emerald400
        : delta <= -1
        ? Tw.rose400
        : null;
    final first = Fmt.firstName(widget.name);

    Widget small(String t) =>
        Text(t.toUpperCase(), style: tx(10, Tw.gray500, weight: bold));
    Widget box(String label, List<Widget> children) => WebCard(
      radius: 12,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [small(label), const SizedBox(height: 8), ...children],
      ),
    );
    Widget big(Object v, Object of, Color c) => Text.rich(
      TextSpan(
        text: '$v',
        style: tx(30, c, weight: black),
        children: [
          TextSpan(
            text: '/$of',
            style: tx(14, Tw.gray500, weight: bold),
          ),
        ],
      ),
    );
    Widget card(List<Widget> children) => WebCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card([
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Tw.blue600.withValues(alpha: .2),
                  shape: BoxShape.circle,
                  border: Border.all(color: Tw.blue500.withValues(alpha: .3)),
                ),
                child: Text(
                  Fmt.initials(widget.name),
                  style: tx(14, Tw.blue400, weight: black),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.name,
                      style: tx(18, Colors.white, weight: black, height: 1.25),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_on(r['week_start'], 'd MMM')} – ${_on(r['week_end'], 'd MMM yyyy')}',
                      style: tx(12, Tw.gray500),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if ('${r['verdict'] ?? ''}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Tag(
                '${r['verdict']}',
                colour: verdict ?? Tw.gray300,
                fill: verdict == null ? Tw.gray700 : null,
                border: verdict == null ? Tw.gray600 : null,
                size: 12,
                weight: black,
                tracking: 0,
                upper: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        PairGrid(
          gap: 12,
          children: [
            box('Average energy this week', [
              big(
                (avg * 10).round(),
                100,
                avg >= 7
                    ? Tw.emerald400
                    : avg >= 5
                    ? Tw.amber400
                    : Tw.rose400,
              ),
              const SizedBox(height: 4),
              Text(
                '${delta >= 0 ? '+' : ''}${(delta * 10).round()} points vs last week',
                style: tx(
                  12,
                  delta >= 0 ? Tw.emerald400 : Tw.rose400,
                  weight: bold,
                ),
              ),
            ]),
            box('Sessions attended', [
              big(
                r['sessions_present'] ?? 0,
                r['sessions_total'] ?? 0,
                Colors.white,
              ),
              const SizedBox(height: 4),
              Text(
                '${r['attendance_pct'] ?? 0}% attendance rate',
                style: tx(12, Tw.gray400, weight: bold),
              ),
            ]),
            box('Training load', [
              const SizedBox(height: 4),
              Text(loadWord(acwr), style: tx(18, loadColour, weight: black)),
              const SizedBox(height: 4),
              Text('ACWR: $acwr', style: tx(10, Tw.gray500)),
            ]),
            box('Alerts this week', [
              Text(
                '$alerts',
                style: tx(
                  30,
                  alerts > 0 ? Tw.amber400 : Tw.emerald400,
                  weight: black,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                alerts == 0 ? 'All clear' : 'See alerts below',
                style: tx(12, Tw.gray400, weight: bold),
              ),
            ]),
          ],
        ),
        const SizedBox(height: 16),
        card([
          small('How energy changed this week'),
          const SizedBox(height: 4),
          _energy(r),
        ]),
        const SizedBox(height: 16),
        card([
          small('Attendance this week'),
          const SizedBox(height: 12),
          _attendance(r),
          const SizedBox(height: 12),
          Text(
            '${r['sessions_present'] ?? 0} out of ${r['sessions_total'] ?? 0} sessions attended',
            style: tx(12, Tw.gray500),
          ),
        ]),
        const SizedBox(height: 12),
        card([
          small('Training load check'),
          const SizedBox(height: 12),
          for (final (label, value) in [
            ("This week's effort", r['acute_load']),
            ('Monthly average', r['chronic_load']),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: tx(12, Tw.gray400))),
                  Text(
                    '${value ?? 0} units',
                    style: tx(12, Colors.white, weight: bold),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: GrowBar(
                  value: acwr / 2,
                  height: 8,
                  track: Tw.gray700,
                  colour: switch (acwr) {
                    > 1.5 => _red,
                    > 1.3 => _amber,
                    < 0.8 => _amber,
                    _ => _green,
                  },
                ),
              ),
              const SizedBox(width: 12),
              Text(loadWord(acwr), style: tx(12, loadColour, weight: black)),
            ],
          ),
          const SizedBox(height: 8),
          Text('Safe zone: 0.8 – 1.3 ratio', style: tx(10, Tw.gray500)),
        ]),
        const SizedBox(height: 16),
        if (alerts > 0) ...[
          card([
            small('Things to watch'),
            for (final f in flags)
              _alert(
                Tw.amber400,
                'Energy dropped sharply on ${_on(f['date'], 'EEEE d MMM')}',
                'Score fell from ${f['from']} to ${f['to']} — a drop of ${f['drop']} points in one day. ${told.isNotEmpty ? Fmt.prose(told.first) : 'Keep an eye on energy levels next week.'}',
              ),
            for (final i in hurt)
              _alert(
                Tw.rose400,
                '${i['body_part']} ${i['injury_type']} — still ${i['status']}',
                '${capital(i['severity'])} severity. Logged on ${i['date_occurred']}. ${capital(staff)} is monitoring during sessions.',
              ),
          ]),
          const SizedBox(height: 16),
        ],
        card([
          small('What to focus on next week'),
          const SizedBox(height: 4),
          Text(
            '${steps.length} step${steps.length == 1 ? '' : 's'} to help $first improve next week',
            style: tx(12, Tw.gray500),
          ),
          const SizedBox(height: 4),
          for (final (i, s) in steps.indexed)
            _step(i, s, i == steps.length - 1),
        ]),
        const SizedBox(height: 16),
        if (coach)
          card([
            small("$staff's personal note (optional)"),
            const SizedBox(height: 12),
            WebInput(
              controller: _note,
              hint: "Add a personal note for $first's parent...",
              lines: 3,
              focus: Tw.blue500,
              capitals: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'This note will appear at the bottom of the PDF',
                    style: tx(10, Tw.gray500),
                  ),
                ),
                const SizedBox(width: 12),
                WebButton(
                  _saved
                      ? '✓ Saved'
                      : _saving
                      ? 'Saving...'
                      : 'Save Note',
                  onTap: _saving ? null : () => _saveNote(r),
                  fill: Tw.blue600,
                  weight: black,
                ),
              ],
            ),
          ])
        else if (_note.text.trim().isNotEmpty)
          card([
            small("$staff's Note"),
            const SizedBox(height: 12),
            Text(_note.text.trim(), style: tx(14, Tw.gray200, height: relaxed)),
          ]),
        const SizedBox(height: 24),
        Text(
          "Generated by AthleteIQ · ${_on(r['generated_at'], 'd MMMM yyyy')}\nThis report is shared with ${widget.name}'s parent/guardian.",
          textAlign: TextAlign.center,
          style: tx(10, Tw.gray500, height: relaxed),
        ),
      ],
    );
  }

  Widget _energy(Json r) {
    final points = [
      for (final s in (r['readiness_scores'] as List? ?? const []))
        if (s is Map && s['score'] is num)
          (
            day: switch (_date(s['date'])) {
              final d? => _days[d.weekday - 1],
              null => '',
            },
            score: ((s['score'] as num) * 10).round(),
          ),
    ];
    if (points.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No check-in data for this week yet.',
            style: tx(12, Tw.gray500),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 140,
          width: double.infinity,
          child: CustomPaint(painter: _EnergyLine(points)),
        ),
        if ('${r['trend_summary'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              Fmt.prose(r['trend_summary']),
              style: tx(12, Tw.gray400, height: relaxed),
            ),
          ),
      ],
    );
  }

  Widget _attendance(Json r) {
    final start = _date(r['week_start']);
    final by = r['attendance_by_day'] as Map? ?? const {};
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < 6 && start != null; i++)
          Builder(
            builder: (_) {
              final day = DateTime(start.year, start.month, start.day + i);
              final status = by[DateFormat('yyyy-MM-dd').format(day)];
              final (mark, colour, fill) = switch (status) {
                'present' => (
                  '✓',
                  Tw.emerald400,
                  Tw.emerald500.withValues(alpha: .2),
                ),
                'absent' => ('✗', Tw.rose400, Tw.rose500.withValues(alpha: .2)),
                _ => ('—', Tw.gray500, Tw.gray700),
              };
              return Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: fill,
                      shape: BoxShape.circle,
                    ),
                    child: Text(mark, style: tx(12, colour, weight: black)),
                  ),
                  const SizedBox(height: 4),
                  Text(_days[i], style: tx(9, Tw.gray500)),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _alert(Color dot, String title, String text) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(top: 6, right: 12),
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: tx(14, Colors.white, weight: bold)),
              const SizedBox(height: 4),
              Text(text, style: tx(12, Tw.gray400, height: relaxed)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _step(int i, Map s, bool last) {
    final (colour, label) = switch (s['tag']) {
      'coach' => (Tw.blue400, 'Coach to action'),
      'home' => (Tw.emerald400, 'Parent to do at home'),
      _ => (Tw.amber400, 'Coach + Parent'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Tw.gray700)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Tw.blue600.withValues(alpha: .2),
              shape: BoxShape.circle,
              border: Border.all(color: Tw.blue500.withValues(alpha: .3)),
            ),
            child: Text('${i + 1}', style: tx(12, Tw.blue400, weight: black)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Fmt.prose(s['title']),
                  style: tx(14, Colors.white, weight: black),
                ),
                const SizedBox(height: 4),
                Text(
                  Fmt.prose(s['description']),
                  style: tx(12, Tw.gray400, height: relaxed),
                ),
                const SizedBox(height: 8),
                Tag(
                  label,
                  colour: colour,
                  weight: black,
                  tracking: 0,
                  upper: false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── what the buttons do ───────────────────────────────────────────────

  Future<void> _saveNote(Json r) async {
    final id = r['report_id'];
    if (id == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    var ok = true;
    try {
      await ref
          .read(athleteRepositoryProvider)
          .saveReportNote(id as Object, _note.text.trim());
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = ok;
    });
    if (!ok) {
      say(context, "The note didn't save. Try again.");
      return;
    }
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _saved = false);
  }

  /// The report as the pages of a PDF, exactly as it looks here.
  Future<void> _pdf(Json r) async {
    final me = ref.read(sessionProvider);
    final sheet = _sheet.currentContext?.findRenderObject();
    if (sheet is! RenderRepaintBoundary || me == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _printing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final image = await sheet.toImage(pixelRatio: 2);
      // Each page takes as much of the strip as fits its shape.
      const margin = 10 * PdfPageFormat.mm;
      final wide = PdfPageFormat.a4.width - margin * 2;
      final tall = PdfPageFormat.a4.height - margin * 2;
      final slice = (image.width * tall / wide).floor();
      final doc = pw.Document(title: '${widget.name} — Weekly Report');
      for (var top = 0; top < image.height; top += slice) {
        final h = (image.height - top).clamp(0, slice);
        final rec = ui.PictureRecorder();
        Canvas(rec).drawImageRect(
          image,
          Rect.fromLTWH(
            0,
            top.toDouble(),
            image.width.toDouble(),
            h.toDouble(),
          ),
          Rect.fromLTWH(0, 0, image.width.toDouble(), h.toDouble()),
          Paint(),
        );
        final part = await rec.endRecording().toImage(image.width, h);
        final png = await part.toByteData(format: ui.ImageByteFormat.png);
        part.dispose();
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(margin),
            build: (_) => pw.Align(
              alignment: pw.Alignment.topCenter,
              child: pw.Image(
                pw.MemoryImage(png!.buffer.asUint8List()),
                width: wide,
              ),
            ),
          ),
        );
      }
      image.dispose();
      final bytes = await doc.save();
      await Printing.sharePdf(
        bytes: bytes,
        filename:
            '${widget.name.replaceAll(RegExp(r'\s+'), '_')}_Report_${_on(r['week_start'], 'd_MMM_yyyy')}.pdf',
      );
      // A copy on the server gives the coach a link to pass on. It has
      // nowhere to go on some servers, and the file is already on the phone.
      final id = r['report_id'];
      if (id != null) {
        try {
          final link = await ref
              .read(athleteRepositoryProvider)
              .uploadReport(me.academyId, id as Object, bytes);
          if (mounted && (link ?? '').isNotEmpty) setState(() => _link = link);
        } catch (_) {}
      }
    } catch (_) {
      if (mounted) {
        say(context, "The PDF couldn't be made. Try again.");
      }
    }
    if (mounted) setState(() => _printing = false);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link!));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  void _whatsApp(Json r, String phone) => openWhatsApp(
    reportMessage(
      widget.name,
      ref.read(sessionProvider)?.academyName ?? 'Academy',
      r,
      _note.text.trim(),
    ),
    phone: phone,
  );
}

/// The report as a WhatsApp message to a parent.
String reportMessage(String name, String academy, Json r, String note) {
  final delta = ((r['delta'] as num? ?? 0) * 10).round();
  final acwr = r['acwr'] as num? ?? 0;
  final flags = (r['flags'] as List? ?? const []).whereType<Map>();
  final hurt = (r['injuries'] as List? ?? const []).whereType<Map>();
  final steps = (r['next_steps'] as List? ?? const []).whereType<Map>();
  final alerts = flags.length + hurt.length;
  return [
    '📊 *$name — Weekly Report*',
    '$academy · Week of ${_on(r['week_start'], 'd MMM')} – ${_on(r['week_end'], 'd MMM')}',
    '',
    '*${r['verdict']}*',
    '',
    '⚡ *Energy:* ${((r['avg_readiness'] as num? ?? 0) * 10).round()}/100${delta == 0 ? '' : ' (${delta > 0 ? '+' : ''}$delta vs last week)'}',
    '📅 *Attendance:* ${r['sessions_present']}/${r['sessions_total']} sessions (${r['attendance_pct']}%)',
    if (acwr > 0)
      '🏋️ *Training Load:* ${loadWord(acwr) == 'Just right' ? 'Good balance' : loadWord(acwr)}',
    if (alerts > 0) ...[
      '',
      '⚠️ *$alerts Alert${alerts > 1 ? 's' : ''} This Week*',
      for (final f in flags)
        '  • Energy drop on ${_on(f['date'], 'EEE d MMM')}',
      for (final i in hurt)
        '  • ${i['body_part']} ${i['injury_type']} — ${i['status']}',
    ],
    if (steps.isNotEmpty) ...[
      '',
      '📋 *Focus Areas for Next Week:*',
      for (final (i, s) in steps.indexed) '${i + 1}. ${Fmt.prose(s['title'])}',
    ],
    if (note.isNotEmpty) ...['', "✍️ *Coach's Note:*", note],
    '',
    '🔗 View full report: ${AppConfig.siteUrl}/login',
    '— $academy via AthleteIQ',
  ].join('\n');
}

class _EnergyLine extends CustomPainter {
  const _EnergyLine(this.points);

  final List<({String day, int score})> points;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(36, 8, size.width - 8, size.height - 22);
    double y(num v) => plot.bottom - plot.height * v / 100;
    double x(int i) => points.length == 1
        ? plot.center.dx
        : plot.left + 6 + (plot.width - 12) * i / (points.length - 1);
    void text(String s, Offset at) {
      final p = TextPainter(
        text: TextSpan(text: s, style: tx(10, Tw.gray500, height: 1)),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      p.paint(canvas, at - Offset(p.width / 2, p.height / 2));
    }

    final grid = Paint()..color = Tw.gray700;
    for (final (v, label) in const [(0, 'Low'), (50, 'Mid'), (100, 'High')]) {
      for (var d = plot.left; d < plot.right; d += 6) {
        canvas.drawLine(Offset(d, y(v)), Offset(d + 3, y(v)), grid);
      }
      text(label, Offset(16, y(v)));
    }
    final line = [
      for (final (i, p) in points.indexed) Offset(x(i), y(p.score)),
    ];
    canvas.drawPath(
      Path()..addPolygon(line, false),
      Paint()
        ..color = Tw.blue500
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    for (final (i, p) in points.indexed) {
      canvas.drawCircle(
        line[i],
        4,
        Paint()
          ..color = p.score < 50
              ? _red
              : p.score < 65
              ? _amber
              : _green,
      );
      text(p.day, Offset(line[i].dx, size.height - 8));
    }
  }

  @override
  bool shouldRepaint(_EnergyLine old) => old.points != points;
}
