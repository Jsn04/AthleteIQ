import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/metrics.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/stage.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/widgets/motion.dart' show PressScale;
import '../../../athlete/data/term_meaning.dart';
import '../../../athlete/presentation/widgets/athlete_cards.dart'
    show readyLevel;

class RiskGauge extends StatelessWidget {
  const RiskGauge(this.value, {super.key});
  final num value;

  @override
  Widget build(BuildContext context) => Semantics(
    label:
        'Injury risk ${value.round()} out of 100. Low below 40, moderate below 70, high from 70.',
    excludeSemantics: true,
    child: OnSeen(
      builder: (_, t, _) => CustomPaint(
        painter: _GaugePainter(value.toDouble(), t),
        child: const SizedBox(height: 92, width: double.infinity),
      ),
    ),
  );
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.value, this.t);
  final double value, t;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width / 2 - 8, size.height - 12);
    final center = Offset(size.width / 2, size.height - 7);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.butt;
    for (final (start, end, colour) in [
      (0.0, .4, Tw.emerald500),
      (.4, .7, Tw.amber500),
      (.7, 1.0, Tw.rose500),
    ]) {
      p.color = colour;
      canvas.drawArc(
        rect,
        math.pi + start * math.pi,
        (end - start) * math.pi,
        false,
        p,
      );
    }
    final angle = math.pi + (value / 100).clamp(0, 1) * t * math.pi;
    final tip =
        center + Offset(math.cos(angle), math.sin(angle)) * (radius - 11);
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = Tw.ink
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 5, Paint()..color = Tw.ink);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value || old.t != t;
}

class LoadBand extends StatelessWidget {
  const LoadBand(this.value, this.bands, {super.key});
  final num? value;
  final Map? bands;

  @override
  Widget build(BuildContext context) {
    final low = bands?['low'],
        caution = bands?['caution'],
        high = bands?['high'];
    if (value == null ||
        value! <= 0 ||
        low is! num ||
        caution is! num ||
        high is! num ||
        low <= 0 ||
        caution <= low ||
        high <= caution) {
      return const _ChartEmpty(
        'More sessions are needed to show training load.',
      );
    }
    final v = value!.toDouble();
    final word = v < low
        ? 'Too little'
        : v <= caution
        ? 'Just right'
        : 'Too much';
    final max = high.toDouble() + .5;
    return Semantics(
      label: 'Training load: $word, ${v.toStringAsFixed(2)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(word, style: tx(18, Tw.ink, weight: bold)),
          Text(loadMeaning(v)!, style: tx(14, Tw.gray400, height: 1.45)),
          const Gap(10),
          OnSeen(
            builder: (_, t, _) => CustomPaint(
              painter: _BandPainter(
                v,
                low.toDouble(),
                caution.toDouble(),
                high.toDouble(),
                max,
                t,
              ),
              child: const SizedBox(height: 24, width: double.infinity),
            ),
          ),
          const Gap(5),
          Row(
            children: [
              for (final word in ['Too little', 'Just right', 'Too much'])
                Expanded(
                  child: Text(
                    word,
                    textAlign: TextAlign.center,
                    style: tx(12, Tw.gray400),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BandPainter extends CustomPainter {
  _BandPainter(this.value, this.low, this.caution, this.high, this.max, this.t);
  final double value, low, caution, high, max, t;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final rect = Rect.fromLTWH(0, 7, width, 10);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)));
    final edges = [0.0, low / max, caution / max, high / max, 1.0];
    final colours = [Tw.amber500, Tw.emerald500, Tw.amber500, Tw.rose500];
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(
        Rect.fromLTRB(edges[i] * width, 7, edges[i + 1] * width, 17),
        Paint()..color = colours[i],
      );
    }
    canvas.restore();
    final x = (value / max).clamp(0.0, 1.0) * width * t;
    canvas.drawCircle(
      Offset(x.clamp(5.0, math.max(5.0, width - 5)), 12),
      7,
      Paint()..color = Tw.ink,
    );
    canvas.drawCircle(
      Offset(x.clamp(5.0, math.max(5.0, width - 5)), 12),
      3,
      Paint()..color = Tw.gray800,
    );
  }

  @override
  bool shouldRepaint(_BandPainter old) =>
      old.value != value ||
      old.t != t ||
      old.low != low ||
      old.caution != caution ||
      old.high != high ||
      old.max != max;
}

/// Seven days of readiness as a line to slide a finger along. Each day gives
/// its score and that day's answers.
class ReadinessSpark extends StatefulWidget {
  const ReadinessSpark(this.rows, {super.key, this.history = const []});
  final List rows;

  /// Check-ins, newest first.
  final List<Json> history;

  @override
  State<ReadinessSpark> createState() => _ReadinessSparkState();
}

class _ReadinessSparkState extends State<ReadinessSpark> {
  int? _picked;

  void _pick(double x, double width, List<(DateTime, double)> points) {
    var to = 0;
    double far(int i) => (_SparkPainter.x(points, i, width) - x).abs();
    for (var i = 1; i < points.length; i++) {
      if (far(i) < far(to)) to = i;
    }
    if (to == _picked) return;
    HapticFeedback.selectionClick();
    setState(() => _picked = to);
  }

  String _answers(DateTime day) {
    for (final r in widget.history) {
      final at = rowTime(r);
      if (at == null || DateTime(at.year, at.month, at.day) != day) continue;
      return [
        for (final m in Metric.all)
          if (r[m.key] != null) '${m.label} ${r[m.key]}',
      ].join('  ·  ');
    }
    return 'No answers saved for this day';
  }

  @override
  Widget build(BuildContext context) {
    final points = <(DateTime, double)>[];
    for (final r in widget.rows) {
      if (r is! Map || r['score'] is! num) continue;
      final date = DateTime.tryParse('${r['date']}');
      if (date != null) points.add((date, (r['score'] as num).toDouble()));
    }
    if (points.isEmpty) return Text('No trend yet', style: tx(12, _stageMuted));
    final picked = _picked != null && _picked! < points.length ? _picked : null;
    final at = picked == null ? null : points[picked];
    return Semantics(
      label:
          'Ready to train trend over seven days. ${points.map((p) => '${p.$1.month}/${p.$1.day}: ${p.$2.round()}').join(', ')}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  at == null
                      ? 'Last 7 days'
                      : DateFormat('EEEE d MMMM').format(at.$1),
                  style: tx(
                    13,
                    at == null ? _stageMuted : Colors.white,
                    weight: semibold,
                  ),
                ),
              ),
              if (at != null)
                Text(
                  '${at.$2.round()}',
                  textScaler: TextScaler.noScaling,
                  style: score(22, Stage.risk(readyLevel(at.$2))),
                ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (_, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _pick(d.localPosition.dx, box.maxWidth, points),
              onHorizontalDragUpdate: (d) =>
                  _pick(d.localPosition.dx, box.maxWidth, points),
              child: OnSeen(
                builder: (_, t, _) => CustomPaint(
                  painter: _SparkPainter(points, t, picked),
                  child: const SizedBox(height: 72, width: double.infinity),
                ),
              ),
            ),
          ),
          Text(
            at == null
                ? 'Slide along the line to see each day'
                : _answers(at.$1),
            style: tx(12.5, _stageMuted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

const _stageMuted = Color(0xFFB4B7CF);

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.points, this.t, this.picked);
  final List<(DateTime, double)> points;
  final double t;
  final int? picked;

  static double x(List<(DateTime, double)> points, int i, double width) {
    if (points.length == 1) return width / 2;
    final first = points.first.$1;
    final span = math.max(1, points.last.$1.difference(first).inDays);
    return 8 + points[i].$1.difference(first).inDays / span * (width - 16);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const line = Color(0xFF34D399);
    Offset at(int i) => Offset(
      x(points, i, size.width),
      size.height - 10 - points[i].$2.clamp(0, 100) / 100 * (size.height - 20),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    if (picked case final i?) {
      canvas.drawLine(
        Offset(at(i).dx, 0),
        Offset(at(i).dx, size.height),
        Paint()..color = Colors.white.withValues(alpha: .22),
      );
    }
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height));
    if (points.length > 1) {
      canvas.drawPath(
        Path.from(path)
          ..lineTo(at(points.length - 1).dx, size.height)
          ..lineTo(at(0).dx, size.height)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [line.withValues(alpha: .24), line.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.5,
    );
    for (var i = 0; i < points.length; i++) {
      final on = i == picked;
      if (on) {
        canvas.drawCircle(
          at(i),
          11,
          Paint()..color = line.withValues(alpha: .25),
        );
      }
      canvas.drawCircle(
        at(i),
        on ? 5.5 : 3.5,
        Paint()..color = on ? Colors.white : line,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SparkPainter old) => true;
}

class WellnessBars extends StatelessWidget {
  const WellnessBars(this.today, this.usual, {super.key, this.onOpen});
  final Json? today;
  final Map? usual;

  /// Opens one of the four on its own.
  final void Function(Metric)? onOpen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (key, label, icon) in [
          ('sleep', 'Sleep', Icons.bedtime_outlined),
          ('energy', 'Energy', Icons.bolt_rounded),
          ('soreness', 'Soreness', Icons.healing_rounded),
          ('mood', 'Mood', Icons.sentiment_satisfied_alt_rounded),
        ])
          SizedBox(
            width: (box.maxWidth - 10) / 2 - .1,
            child: _metric(key, label, icon),
          ),
      ],
    ),
  );

  Widget _metric(String key, String label, IconData icon) {
    final value = today?[key], base = usual?[key];
    final n = value is num ? value : null;
    final delta = n != null && base is num ? n - base : null;
    final same = delta != null && delta.abs() < .5;
    final worse =
        !same && delta != null && (key == 'soreness' ? delta > 0 : delta < 0);
    final colour = delta == null
        ? Tw.indigo500
        : worse
        ? Tw.rose500
        : Tw.emerald500;
    final comparison = delta == null
        ? 'No usual level yet'
        : same
        ? 'Same as usual'
        : delta > 0
        ? 'Higher than usual'
        : 'Lower than usual';
    final word = n == null
        ? null
        : Metric.all.firstWhere((m) => m.key == key).wordFor(n.round());
    final open = onOpen;
    return Semantics(
      button: open != null,
      label: '$label, ${n ?? 'no data'}, ${word ?? ''}, $comparison',
      child: PressScale(
        onTap: open == null
            ? null
            : () => open(Metric.all.firstWhere((m) => m.key == key)),
        child: AppCard.inset(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colour, size: 21),
              const Gap(5),
              Text(label, style: tx(14, Tw.ink, weight: semibold)),
              if (n != null) ...[
                Figure('$n/10', style: score(23, Tw.ink)),
                const Gap(7),
                GrowBar(value: (n / 10).clamp(0, 1).toDouble(), colour: colour),
              ],
              if (word != null)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    word,
                    style: tx(14, Tw.ink, weight: semibold, height: 1.35),
                  ),
                ),
              Text(
                n == null ? 'No check-in' : comparison,
                style: tx(12, Tw.gray400),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HistoryStrip extends StatelessWidget {
  const HistoryStrip(this.history, this.attendance, {super.key});
  final List<Json> history, attendance;

  @override
  Widget build(BuildContext context) {
    String date(Object? v) => '${v ?? ''}'.split('T').first;
    final checks = {for (final r in history) date(r['created_at']): true};
    final marks = {
      for (final r in attendance)
        date(r['date'] ?? r['created_at']): r['status'],
    };
    final now = DateTime.now().toUtc().add(
      const Duration(hours: 5, minutes: 30),
    );
    final days = [
      for (var i = 27; i >= 0; i--)
        DateTime.utc(
          now.year,
          now.month,
          now.day - i,
        ).toIso8601String().split('T').first,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final attendanceRow in [false, true]) ...[
          Text(
            attendanceRow ? 'Attendance' : 'Check-ins',
            style: tx(14, Tw.ink, weight: semibold),
          ),
          const Gap(7),
          Semantics(
            label:
                '${attendanceRow ? 'Attendance' : 'Check-ins'} for the last 28 days. ${days.where((d) => attendanceRow ? marks.containsKey(d) : checks.containsKey(d)).length} recorded days.',
            child: LayoutBuilder(
              builder: (_, box) => Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final d in days)
                    Tooltip(
                      message:
                          '$d: ${attendanceRow
                              ? marks[d] ?? 'No mark'
                              : checks.containsKey(d)
                              ? 'Checked in'
                              : 'No check-in'}',
                      child: Container(
                        width: (box.maxWidth - 12 * 4) / 13,
                        height: 15,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: attendanceRow
                              ? marks[d] == 'present'
                                    ? Tw.emerald500
                                    : marks[d] == 'absent'
                                    ? Tw.rose500
                                    : Tw.gray700
                              : checks.containsKey(d)
                              ? Tw.indigo500
                              : Tw.gray700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Gap(12),
        ],
        Text(
          'Last 28 days. Dark cells have no record.',
          style: tx(12, Tw.gray400),
        ),
      ],
    );
  }
}

class SessionBars extends StatelessWidget {
  const SessionBars(this.logs, {super.key});
  final List<Json> logs;

  @override
  Widget build(BuildContext context) {
    final rows = logs
        .take(14)
        .toList()
        .reversed
        .where((r) => (r['duration'] ?? r['session_duration']) is num)
        .toList();
    if (rows.isEmpty) return const _ChartEmpty('No session minutes yet.');
    final max = rows
        .map((r) => (r['duration'] ?? r['session_duration']) as num)
        .reduce(math.max)
        .clamp(1, double.infinity);
    return Semantics(
      label:
          'Session minutes, oldest to newest. ${rows.map((r) => '${r['duration'] ?? r['session_duration']} minutes, ${r['intensity'] ?? 'unrated'} effort').join('; ')}',
      child: OnSeen(
        builder: (_, t, _) => SizedBox(
          height: 92,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final r in rows)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Tooltip(
                      message:
                          '${r['duration'] ?? r['session_duration']} min, ${r['intensity'] ?? 'unrated'} effort',
                      child: Container(
                        height:
                            88 *
                            (((r['duration'] ?? r['session_duration']) as num) /
                                    max)
                                .clamp(0, 1) *
                            t,
                        decoration: BoxDecoration(
                          color: switch (r['intensity']) {
                            'High' || 'Intense' => Tw.rose500,
                            'Medium' || 'Moderate' => Tw.amber500,
                            'Low' => Tw.emerald500,
                            _ => Tw.gray500,
                          },
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: tx(14, Tw.gray400));
}
