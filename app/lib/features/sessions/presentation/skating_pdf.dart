import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/json.dart';
import '../application/skating_plan.dart';

const _ink = PdfColor.fromInt(0xFF0F2438);
const _soft = PdfColor.fromInt(0xFF4F6579);
const _line = PdfColor.fromInt(0xFFCFDBE6);
const _coral = PdfColor.fromInt(0xFFC93F2C);
const _blue = PdfColor.fromInt(0xFF0B5FB0);

pw.TextStyle _t(double size, {PdfColor ink = _ink, bool bold = false}) =>
    pw.TextStyle(
      fontSize: size,
      color: ink,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );

class _Paper {
  _Paper(this.academy);

  final String academy;
  final _shots = <String, pw.MemoryImage>{};
  late final pw.Document doc;

  Future<void> open(String title, Iterable<Json> plans) async {
    final fonts = [
      for (final w in ['Regular', 'Bold'])
        pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-$w.ttf')),
    ];
    doc = pw.Document(
      title: title,
      theme: pw.ThemeData.withFont(base: fonts[0], bold: fonts[1]),
    );
    for (final key in {for (final p in plans) ...planPictures(p)}) {
      try {
        final b = await rootBundle.load(drillPicture(key));
        _shots[key] = pw.MemoryImage(b.buffer.asUint8List());
      } catch (_) {
        // A drill newer than this app has no picture here. It still prints.
      }
    }
  }

  void page(String title, String sub, List<pw.Widget> children) => doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 30),
      footer: (c) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            academy.isEmpty
                ? 'Made with AthleteIQ'
                : '$academy, made with AthleteIQ',
            style: _t(8, ink: _soft),
          ),
          pw.Text(
            '${c.pageNumber} / ${c.pagesCount}',
            style: _t(8, ink: _soft),
          ),
        ],
      ),
      build: (_) => [
        pw.Container(
          width: double.infinity,
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.all(16),
          decoration: pw.BoxDecoration(
            color: _ink,
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(title, style: _t(17, ink: PdfColors.white, bold: true)),
              pw.SizedBox(height: 4),
              pw.Text(
                sub,
                style: _t(10, ink: const PdfColor.fromInt(0xFFD5E2EE)),
              ),
            ],
          ),
        ),
        ...children,
      ],
    ),
  );

  List<pw.Widget> session(Json plan) {
    final changes = jsonList(plan['modifications']);
    return [
      if (plan['warning'] case final String warning)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Text(warning, style: _t(10, ink: _coral, bold: true)),
        ),
      for (final b in jsonList(plan['blocks']))
        for (final (i, d) in jsonList(b['drills']).indexed)
          // The name of a block stays with its first drill.
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (i == 0)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 6, bottom: 5),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('${b['name']}', style: _t(13, bold: true)),
                      pw.Text(
                        '${b['duration_min']} min',
                        style: _t(11, bold: true),
                      ),
                    ],
                  ),
                ),
              _drill(d),
            ],
          ),
      if (changes.isNotEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
          child: pw.Text(
            'Who does something different',
            style: _t(12, bold: true),
          ),
        ),
      for (final c in changes)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 4),
          child: pw.Text(
            '${c['athlete_name']}: ${c['modification']}',
            style: _t(9.5),
          ),
        ),
    ];
  }

  pw.Widget _drill(Json d) {
    final key = d['lesson'];
    final shot = _shots[planShows(d)];
    final look = d['look_for'];
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _line, width: .7)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (shot != null)
            pw.Padding(
              padding: const pw.EdgeInsets.only(right: 11),
              child: pw.Image(shot, width: 73, height: 61),
            ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('${d['name']}', style: _t(11, bold: true)),
                pw.SizedBox(height: 2),
                if (d['sets'] == null)
                  pw.Text(
                    [d['setup'], ?d['safety']].join(' '),
                    style: _t(9, ink: _soft),
                  )
                else ...[
                  pw.Text(dose(d), style: _t(10, ink: _blue, bold: true)),
                  pw.SizedBox(height: 1),
                  pw.Text('Say: ${d['coaching_cue']}', style: _t(8.5)),
                  if (look is List && look.isNotEmpty)
                    pw.Text(
                      'Look at: ${look.first}',
                      style: _t(8.5, ink: _soft),
                    ),
                  if (key != null)
                    pw.UrlLink(
                      destination: '${lessonUri('$key')}',
                      child: pw.Text(
                        'Open this drill in 3D',
                        style: _t(8, ink: _blue),
                      ),
                    ),
                ],
              ],
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Text('${d['duration_min']} min', style: _t(9.5, ink: _soft)),
          pw.SizedBox(width: 8),
          // To tick when it is done.
          pw.Container(
            width: 12,
            height: 12,
            decoration: pw.BoxDecoration(border: pw.Border.all(color: _soft)),
          ),
        ],
      ),
    );
  }

  pw.Widget day(Json d) {
    final sessions = jsonList(d['sessions']);
    return pw.Container(
      constraints: const pw.BoxConstraints(minHeight: 46),
      padding: const pw.EdgeInsets.symmetric(vertical: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _line, width: .7)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 96,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('${d['day']}', style: _t(12, bold: true)),
                if (d['race'] == true)
                  pw.Text('Race', style: _t(10, ink: _coral, bold: true)),
              ],
            ),
          ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (sessions.isEmpty)
                  pw.Text(
                    d['race'] == true ? 'Race day' : 'Rest',
                    style: _t(10, ink: _soft),
                  ),
                for (final s in sessions) ...[
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          '${s['session_title']}',
                          style: _t(10.5, bold: true),
                        ),
                      ),
                      pw.Text(
                        '${planMinutes(s)} min',
                        style: _t(10, bold: true),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    [
                      for (final x in planDrills(s))
                        if (planKey(x.drill) != null) '${x.drill['name']}',
                    ].join(', '),
                    style: _t(8.5, ink: _soft),
                  ),
                  pw.SizedBox(height: 5),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _sub(Json plan) =>
    '${levelName(plan['level'])}   |   ${planMinutes(plan)} minutes';

/// One session on paper: pictures, sets, reps and rest, a box to tick and a
/// link to the 3D for every drill.
Future<Uint8List> sessionPdf(Json plan, {String academy = ''}) async {
  final p = _Paper(academy);
  await p.open('${plan['session_title']}', [plan]);
  p.page(
    '${plan['session_title']}',
    '${_sub(plan)}   |   Date: ______________',
    p.session(plan),
  );
  return p.doc.save();
}

/// A week on paper: one page to pin up, then every day on its own page.
Future<Uint8List> weekPdf(Json week, {String academy = ''}) async {
  final p = _Paper(academy);
  final days = jsonList(week['days']);
  await p.open('Week plan', [for (final d in days) ...jsonList(d['sessions'])]);
  p.page(
    'Week plan',
    '${levelName(week['level'])}   |   Week of: ______________',
    [
      for (final d in days) p.day(d),
      pw.SizedBox(height: 8),
      pw.Text('${week['note']}', style: _t(9.5)),
    ],
  );
  for (final d in days) {
    for (final s in jsonList(d['sessions'])) {
      p.page('${d['day']}: ${s['session_title']}', _sub(s), p.session(s));
    }
  }
  return p.doc.save();
}
