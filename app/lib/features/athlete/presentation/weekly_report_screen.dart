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
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../auth/application/auth_providers.dart';
import '../application/athlete_providers.dart';
import 'widgets/athlete_cards.dart';

/// The weekly report, over whichever page it was opened from. A coach can
/// add a note and send it to the parent; a parent only reads it.
Future<void> showWeeklyReport(BuildContext context, String name) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => WeeklyReport(name: name),
      ),
    );

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

DateTime? _date(Object? v) => DateTime.tryParse('${v ?? ''}');
String _on(Object? v, String pattern) {
  final d = _date(v);
  return d == null ? '–' : DateFormat(pattern).format(d);
}

String loadWord(num acwr) => switch (acwr) {
  0 => 'Not enough data yet',
  > 1.5 => 'Too much, rest needed',
  > 1.3 => 'Getting high, ease off',
  < 0.8 => 'Too little, build it up',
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

  /// The unfinished week, once somebody asked to see it.
  Json? _soFar;
  bool _asking = false;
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

  Future<void> _askSoFar() async {
    final me = ref.read(sessionProvider);
    if (me == null || _asking) return;
    setState(() => _asking = true);
    Json? got;
    try {
      got = await ref
          .read(athleteRepositoryProvider)
          .weeklyReport(me.academyId, widget.name, soFar: true);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _asking = false;
      if (got != null && got['week_in_progress'] == false) _soFar = got;
    });
    if (_soFar == null) {
      await say(context, "The report didn't load. Try again in a minute.");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_soFar case final r?) return _report(r);
    final report = ref.watch(weeklyReportProvider(widget.name));
    return report.when(
      skipLoadingOnRefresh: true,
      loading: () => _page([const PageSkeleton()]),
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

  Widget _page(List<Widget> children, {String? sub, Widget? bottom}) => AppPage(
    title: 'Weekly report',
    sub: sub ?? widget.name,
    pacer: false,
    leading: RoundIcon(Icons.close_rounded, label: 'Close', onTap: _close),
    bottom: bottom == null
        ? null
        : SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: bottom,
            ),
          ),
    children: children,
  );

  Widget _failed() => _page([
    LoadFailed(
      onRetry: () => ref.invalidate(weeklyReportProvider(widget.name)),
    ),
  ]);

  // ── before the weekend ────────────────────────────────────────────────

  Widget _inProgress(Json r) {
    final left = (r['days_remaining'] as num? ?? 0).toInt();
    return _page([
      Stage(
        centre: const Offset(.5, .3),
        padding: const EdgeInsets.fromLTRB(22, 32, 22, 26),
        child: Column(
          children: [
            Dial(
              value: (7 - left) / 7 * 100,
              colour: const Color(0xFF818CF8),
              size: 148,
              stroke: 12,
              track: Stage.track,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${7 - left}', style: score(58, Colors.white)),
                  Text('of 7 days', style: tx(13, Stage.muted)),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'The week is still running',
              textAlign: TextAlign.center,
              style: tx(
                21,
                Colors.white,
                weight: bold,
                tracking: tight,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "${Fmt.firstName(widget.name)}'s report is ready on ${_on(r['week_end'], 'EEEE d MMMM')}, with attendance, training load, injuries and a plan for next week.",
              textAlign: TextAlign.center,
              style: tx(14.5, Stage.muted, height: 1.55),
            ),
          ],
        ),
      ),
      const Gap(12),
      PairGrid(
        children: [
          StatCard(label: 'Check-ins so far', value: r['checkins_so_far'] ?? 0),
          StatCard(label: 'Sessions so far', value: r['sessions_so_far'] ?? 0),
        ],
      ),
      if ((r['checkins_so_far'] as num? ?? 0) +
              (r['sessions_so_far'] as num? ?? 0) >
          0) ...[
        const Gap(18),
        AppButton(
          _asking ? 'Writing it' : 'See the week so far',
          onTap: _askSoFar,
          busy: _asking,
          fill: Tw.indigo600,
          wide: true,
        ),
      ],
    ], sub: '${widget.name}  ·  from ${_on(r['week_start'], 'd MMMM')}');
  }

  // ── the report ────────────────────────────────────────────────────────

  Widget _report(Json r) {
    final me = ref.watch(sessionProvider);
    final coach = me?.isCoach ?? false;
    final phone = coach
        ? '${ref.watch(recordProvider(widget.name)).value?['parent_phone'] ?? ''}'
              .trim()
        : '';
    return _page(
      [
        if (_link != null) ...[
          QuietButton(
            _copied ? 'Copied' : 'Copy the link to the PDF',
            icon: _copied ? Icons.check_rounded : Icons.link_rounded,
            onTap: _copy,
          ),
          const Gap(12),
        ],
        RepaintBoundary(
          key: _sheet,
          child: ColoredBox(
            color: Tw.gray900,
            child: _body(r, coach, me?.staffWord ?? 'coach'),
          ),
        ),
      ],
      sub: '${widget.name}  ·  ${_span(r)}',
      bottom: Row(
        children: [
          Expanded(
            child: AppButton(
              _printing ? 'Making it' : 'PDF',
              icon: Icons.ios_share_rounded,
              onTap: () => _pdf(r),
              busy: _printing,
              fill: phone.isEmpty ? Tw.indigo600 : Tw.gray850,
              wide: true,
            ),
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: AppButton(
                'Send to parent',
                icon: Icons.send_rounded,
                onTap: () => _whatsApp(r, phone),
                fill: Tw.green600,
                wide: true,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _span(Json r) => switch (r['so_far']) {
    {'day': final day, 'of': final of} => 'Day $day of $of, the week so far',
    _ => '${_on(r['week_start'], 'd MMM')} to ${_on(r['week_end'], 'd MMM')}',
  };

  Widget _card(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Label(title, size: 12), ...children],
      ),
    ),
  );

  Widget _body(Json r, bool coach, String staff) {
    final energy = ((r['avg_readiness'] as num? ?? 0) * 10).round();
    final delta = ((r['delta'] as num? ?? 0) * 10).round();
    final acwr = r['acwr'] as num? ?? 0;
    final flags = rowsOf(r['flags']);
    final hurt = rowsOf(r['injuries']);
    final steps = rowsOf(r['next_steps']);
    final told = r['flag_descriptions'] as List? ?? const [];
    final alerts = flags.length + hurt.length;
    final level = energy >= 60
        ? 'green'
        : energy >= 45
        ? 'yellow'
        : 'red';
    final load = switch (acwr) {
      0 => Tw.gray500,
      > 1.5 => Tw.rose500,
      > 1.3 || < 0.8 => Tw.amber500,
      _ => Tw.emerald500,
    };
    final verdict = '${r['verdict'] ?? ''}';
    final note = _note.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stage(
          light: Stage.risk(level),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Dial(
                value: energy,
                colour: Stage.risk(level),
                size: 116,
                stroke: 10,
                track: Stage.track,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$energy', style: score(46, Colors.white)),
                    Text('Energy', style: tx(12, Stage.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.name,
                      style: tx(
                        19,
                        Colors.white,
                        weight: bold,
                        tracking: tight,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(_span(r), style: tx(13, Stage.muted)),
                    if (verdict.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        verdict,
                        style: tx(
                          14.5,
                          Stage.risk(level),
                          weight: semibold,
                          height: 1.35,
                        ),
                      ),
                    ],
                    if (delta != 0)
                      Text(
                        '${delta > 0 ? 'Up' : 'Down'} ${delta.abs()} on last week',
                        style: tx(13, Stage.muted, height: 1.5),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PairGrid(
          children: [
            StatCard(
              label: 'Attendance',
              value:
                  '${r['sessions_present'] ?? 0}/${r['sessions_total'] ?? 0}',
              sub: '${r['attendance_pct'] ?? 0}% of sessions',
            ),
            StatCard(
              label: 'Things to watch',
              value: alerts,
              colour: alerts > 0 ? Tw.amber400 : Tw.emerald400,
              sub: alerts == 0 ? 'All clear' : 'Listed below',
            ),
          ],
        ),
        if ('${r['performance'] ?? ''}'.isNotEmpty)
          _card('Performance over time', [
            const SizedBox(height: 8),
            Text(
              '${r['performance']}',
              style: tx(16, Tw.ink, weight: semibold, height: 1.45),
            ),
          ]),
        _card('Energy through the week', [
          const SizedBox(height: 16),
          _energy(r),
        ]),
        _card('Sessions attended', [
          const SizedBox(height: 16),
          _attendance(r),
        ]),
        _card('Training load', [
          const SizedBox(height: 10),
          Text(
            loadWord(acwr),
            style: tx(19, acwrColour(acwr), weight: bold, height: 1.3),
          ),
          const SizedBox(height: 14),
          _LoadScale(acwr.toDouble(), load),
          const SizedBox(height: 16),
          for (final (label, value) in [
            ("This week's effort", r['acute_load']),
            ('Their monthly average', r['chronic_load']),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: tx(14, Tw.gray400))),
                  Text(
                    '${value ?? 0}',
                    style: tx(14, Tw.ink, weight: semibold),
                  ),
                ],
              ),
            ),
        ]),
        if (alerts > 0)
          _card('Things to watch', [
            for (final f in flags)
              _alert(
                Tw.amber500,
                'Energy dropped on ${_on(f['date'], 'EEEE d MMM')}',
                'From ${f['from']} to ${f['to']} in a day. ${told.isNotEmpty ? Fmt.prose(told.first) : 'Worth keeping an eye on next week.'}',
              ),
            for (final i in hurt)
              _alert(
                Tw.rose500,
                '${i['body_part']} ${'${i['injury_type']}'.toLowerCase()}, still ${i['status']}',
                '${capital(i['severity'])}, logged on ${_on(i['date_occurred'], 'd MMMM')}. ${capital(staff)} is watching it in sessions.',
              ),
          ]),
        if (steps.isNotEmpty)
          _card('What to work on next week', [
            for (final (i, s) in steps.indexed) _step(i, s),
          ]),
        if (coach)
          _card('A note from you', [
            const SizedBox(height: 12),
            AppInput(
              controller: _note,
              hint: "Something for ${Fmt.firstName(widget.name)}'s parents",
              lines: 3,
              capitals: TextCapitalization.sentences,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'It goes at the end of the PDF.',
                    style: tx(13, Tw.gray500),
                  ),
                ),
                const SizedBox(width: 12),
                if (r['report_id'] != null)
                  AppButton(
                    _saved
                        ? 'Saved'
                        : _saving
                        ? 'Saving'
                        : 'Save note',
                    icon: _saved ? Icons.check_rounded : null,
                    onTap: () => _saveNote(r),
                    busy: _saving,
                    fill: Tw.indigo600,
                  ),
              ],
            ),
          ])
        else if (note.isNotEmpty)
          _card('From the $staff', [
            const SizedBox(height: 10),
            Text(note, style: tx(15, Tw.gray200, height: 1.55)),
          ]),
        const SizedBox(height: 20),
        Text(
          "AthleteIQ, ${_on(r['generated_at'], 'd MMMM yyyy')}. Shared with ${widget.name}'s parents.",
          textAlign: TextAlign.center,
          style: tx(12.5, Tw.gray500, height: 1.5),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _energy(Json r) {
    final points = [
      for (final s in rowsOf(r['readiness_scores']))
        if (s['score'] is num)
          (
            day: switch (_date(s['date'])) {
              final d? => _days[d.weekday - 1],
              null => '',
            },
            score: ((s['score'] as num) * 10).round(),
          ),
    ];
    if (points.isEmpty) {
      return Text(
        'No check-ins this week, so there is nothing to draw.',
        style: tx(14, Tw.gray500, height: 1.5),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 150,
          child: CustomPaint(painter: _EnergyLine(points, Look.on)),
        ),
        if ('${r['trend_summary'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              Fmt.prose(r['trend_summary']),
              style: tx(14, Tw.gray400, height: 1.55),
            ),
          ),
      ],
    );
  }

  Widget _attendance(Json r) {
    final start = _date(r['week_start']);
    final by = r['attendance_by_day'] as Map? ?? const {};
    if (start == null) return const SizedBox.shrink();
    return Row(
      children: [
        for (var i = 0; i < 6; i++)
          Expanded(
            child: Builder(
              builder: (_) {
                final day = DateTime(start.year, start.month, start.day + i);
                final status = by[DateFormat('yyyy-MM-dd').format(day)];
                final (icon, ink, fill) = switch (status) {
                  'present' => (
                    Icons.check_rounded,
                    Colors.white,
                    Tw.emerald500,
                  ),
                  'absent' => (
                    Icons.close_rounded,
                    Tw.rose400,
                    Tw.rose500.withValues(alpha: .16),
                  ),
                  _ => (Icons.remove_rounded, Tw.gray500, Tw.gray850),
                };
                return Semantics(
                  label: '${_days[i]}, ${status ?? 'no session'}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: fill,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: 19, color: ink),
                      ),
                      const SizedBox(height: 6),
                      Text(_days[i], style: tx(12, Tw.gray500)),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _alert(Color dot, String title, String text) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 9,
          height: 9,
          margin: const EdgeInsets.only(top: 6, right: 13),
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: tx(15, Tw.ink, weight: semibold, height: 1.35),
              ),
              const SizedBox(height: 3),
              Text(text, style: tx(14, Tw.gray400, height: 1.5)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _step(int i, Json s) {
    final (colour, label) = switch (s['tag']) {
      'coach' => (Tw.blue400, 'For the coach'),
      'home' => (Tw.emerald400, 'At home'),
      _ => (Tw.amber400, 'Both'),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Tw.indigo500.withValues(alpha: .16),
              shape: BoxShape.circle,
            ),
            child: Text('${i + 1}', style: score(17, Tw.indigo400)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Fmt.prose(s['title']),
                  style: tx(15, Tw.ink, weight: semibold, height: 1.35),
                ),
                const SizedBox(height: 3),
                Text(
                  Fmt.prose(s['description']),
                  style: tx(14, Tw.gray400, height: 1.5),
                ),
                const SizedBox(height: 9),
                Tag(label, colour: colour),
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
      final doc = pw.Document(title: '${widget.name}, weekly report');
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

/// Where this week's load sits against the usual, with the safe part marked.
class _LoadScale extends StatelessWidget {
  const _LoadScale(this.ratio, this.colour);

  final double ratio;
  final Color colour;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      double x(double v) => box.maxWidth * (v / 2).clamp(0, 1);
      return Semantics(
        label: ratio == 0
            ? 'No load ratio yet'
            : 'Load ratio $ratio, the safe range is 0.8 to 1.3',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 22,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 7,
                    height: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Tw.gray850,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  Positioned(
                    left: x(.8),
                    width: x(1.3) - x(.8),
                    top: 7,
                    height: 8,
                    child: ColoredBox(
                      color: Tw.emerald500.withValues(alpha: .5),
                    ),
                  ),
                  if (ratio > 0)
                    Positioned(
                      left: (x(ratio) - 11).clamp(0, box.maxWidth - 22),
                      top: 0,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: colour,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${ratio == 0 ? '' : '${ratio.toStringAsFixed(2)} times their usual week. '}Green is the safe range, 0.8 to 1.3.',
              style: tx(13, Tw.gray500, height: 1.45),
            ),
          ],
        ),
      );
    },
  );
}

class _EnergyLine extends CustomPainter {
  const _EnergyLine(this.points, this.look);

  final List<({String day, int score})> points;
  final Look look;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(34, 8, size.width - 8, size.height - 26);
    double y(num v) => plot.bottom - plot.height * v / 100;
    double x(int i) => points.length == 1
        ? plot.center.dx
        : plot.left + 8 + (plot.width - 16) * i / (points.length - 1);
    void text(String s, Offset at) {
      final p = TextPainter(
        text: TextSpan(text: s, style: tx(11.5, look.faint, height: 1)),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      p.paint(canvas, at - Offset(p.width / 2, p.height / 2));
    }

    final grid = Paint()..color = look.line;
    for (final v in const [0, 50, 100]) {
      canvas.drawLine(Offset(plot.left, y(v)), Offset(plot.right, y(v)), grid);
      text('$v', Offset(13, y(v)));
    }
    final line = [
      for (final (i, p) in points.indexed) Offset(x(i), y(p.score)),
    ];
    canvas.drawPath(
      Path()..addPolygon(line, false),
      Paint()
        ..color = Tw.indigo500
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final (i, p) in points.indexed) {
      canvas
        ..drawCircle(line[i], 7, Paint()..color = look.card)
        ..drawCircle(
          line[i],
          4.5,
          Paint()
            ..color = p.score < 50
                ? Tw.rose500
                : p.score < 65
                ? Tw.amber500
                : Tw.emerald500,
        );
      text(p.day, Offset(line[i].dx, size.height - 8));
    }
  }

  @override
  bool shouldRepaint(_EnergyLine old) =>
      old.points != points || old.look != look;
}
