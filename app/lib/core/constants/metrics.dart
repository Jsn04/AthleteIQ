import 'package:material_ui/material_ui.dart';

import '../ui/tw.dart';

/// The four check-in ratings: what is asked, what each number means, and what
/// to say about it. The words matter as much as the slider. When everyone
/// reads "7" the same way, the readiness score built on it is worth more.
///
/// These are the website's words (`checkin/metrics.js`). Change both together.
class Metric {
  const Metric({
    required this.key,
    required this.label,
    required this.ask,
    required this.track,
    required this.low,
    required this.high,
    required this.words,
    required this.why,
    this.highIsBad = false,
  });

  final String key;
  final String label;
  final String ask;

  /// The number's colour, deep enough to read in the light look, and the
  /// stronger one used for bars and sliders.
  Color get colour => switch (key) {
    'energy' => Tw.blue400,
    'sleep' => Tw.purple400,
    'soreness' => Tw.red400,
    _ => Tw.yellow400,
  };
  final Color track;
  final String low;
  final String high;

  /// For 1–2, 3–4, 5–6, 7–8 and 9–10.
  final List<String> words;
  final String why;

  /// True for soreness, where a high number is a bad sign.
  final bool highIsBad;

  String wordFor(int value) => words[((value / 2).ceil() - 1).clamp(0, 4)];

  static const all = [
    Metric(
      key: 'energy',
      label: 'Energy',
      ask: 'How much energy do you have right now?',
      track: Tw.blue500,
      low: 'Drained',
      high: 'Full of energy',
      words: ['Running on empty', 'Tired', 'Okay', 'Good', 'Full of energy'],
      why: 'Low energy for several days is often the first sign of too much training.',
    ),
    Metric(
      key: 'sleep',
      label: 'Sleep',
      ask: 'How well did you sleep last night?',
      track: Tw.purple500,
      low: 'Barely slept',
      high: 'Slept great',
      words: ['Barely slept', 'Restless', 'Okay', 'Slept well', 'Slept great'],
      why: 'Sleep is when your body repairs itself after training.',
    ),
    Metric(
      key: 'soreness',
      label: 'Soreness',
      ask: 'How sore does your body feel?',
      highIsBad: true,
      track: Tw.red500,
      low: 'Not sore',
      high: 'Very sore',
      words: [
        'Fresh',
        'A little sore',
        'Noticeably sore',
        'Very sore',
        'Hurts to move',
      ],
      why: 'Soreness that keeps climbing is an early warning for injury.',
    ),
    Metric(
      key: 'mood',
      label: 'Mood',
      ask: 'How is your mood today?',
      track: Tw.yellow500,
      low: 'Really low',
      high: 'Feeling great',
      words: ['Really low', 'A bit down', 'Okay', 'Good', 'Feeling great'],
      why: 'Stress outside sport slows recovery too, so it counts.',
    ),
  ];
}

const bodyParts = [
  'Neck', 'Shoulder', 'Arm', 'Wrist', 'Back', 'Hip', 'Groin', //
  'Hamstring', 'Thigh', 'Knee', 'Calf', 'Ankle', 'Foot',
];

const checkinReasons = [
  'New pain',
  'Feeling ill',
  'Exams or school stress',
  'Travelled',
  'Skipped a meal',
  'Competition soon',
];

enum Tone {
  good,
  bad,
  same;

  Color get colour => switch (this) {
    good => Tw.emerald400,
    bad => Tw.amber400,
    same => Tw.gray400,
  };
}

typedef Versus = ({String text, Tone tone});

DateTime? rowTime(Map<String, dynamic> row) =>
    DateTime.tryParse('${row['created_at'] ?? row['date'] ?? ''}')?.toLocal();

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// What earlier check-ins say: newest first, without today's or a trainer's.
class CheckinHistory {
  CheckinHistory._(this.before, this.streak, this.total, this.today);

  factory CheckinHistory.of(List<Map<String, dynamic>> rows, {DateTime? now}) {
    final own = [
      for (final r in rows)
        if (r['logged_by'] != 'trainer' && rowTime(r) != null) r,
    ];
    final today = _day(now ?? DateTime.now());
    final days = {for (final r in own) _day(rowTime(r)!)};
    var streak = 0;
    // Today is still to come, so a missing one does not end the run.
    var at = days.contains(today)
        ? today
        : DateTime(today.year, today.month, today.day - 1);
    while (days.contains(at)) {
      streak++;
      at = DateTime(at.year, at.month, at.day - 1);
    }
    return CheckinHistory._(
      [
        for (final r in own)
          if (_day(rowTime(r)!) != today) r,
      ],
      streak,
      own.length,
      own.where((r) => _day(rowTime(r)!) == today).firstOrNull,
    );
  }

  final List<Map<String, dynamic>> before;
  final int streak;
  final int total;
  final Map<String, dynamic>? today;

  /// Their average over the last seven check-ins, once there are three.
  double? usual(String key) {
    final vals = [
      for (final r in before.take(7))
        if (r[key] is num) r[key] as num,
    ];
    if (vals.length < 3) return null;
    return vals.reduce((a, b) => a + b) / vals.length;
  }

  /// Today against the usual.
  Versus? compare(Metric m, int value) {
    final average = usual(m.key);
    if (average == null) return null;
    final gap = value - average;
    if (gap.abs() < 1) return (text: 'About your usual', tone: Tone.same);
    final better = m.highIsBad ? gap < 0 : gap > 0;
    final size = (gap.abs() * 10).round() / 10;
    final said = size == size.roundToDouble() ? '${size.round()}' : '$size';
    return (
      text: '$said ${gap > 0 ? 'above' : 'below'} your usual',
      tone: better ? Tone.good : Tone.bad,
    );
  }
}

/// One thing worth doing about today's answers, the most pressing first.
String checkinAdvice(
  Map<String, int> form,
  List<String> reasons,
  String coach,
) {
  final soreness = form['soreness']!;
  if (reasons.contains('New pain') || soreness >= 9) {
    return "Speak to your $coach before you train, and don't push through pain.";
  }
  if (reasons.contains('Feeling ill')) {
    return "Tell your $coach you're unwell before you train. Rest may be the better session today.";
  }
  if (soreness >= 7) {
    return 'Take a longer warm-up and tell your $coach which part is sore.';
  }
  if (form['sleep']! <= 4) {
    return 'Go a little easier today if you can, and aim for an earlier night.';
  }
  if (form['energy']! <= 4) {
    return "Have some food and water before training. If it doesn't lift, say so.";
  }
  if (form['mood']! <= 4) {
    return 'Rough days happen. A short breathing exercise in MindLab can help, and so can talking to your $coach or someone at home.';
  }
  return 'Nothing stands out today. Have a good session.';
}

/// The website's icon for a rating, on its 24-unit grid.
class MetricIcon extends StatelessWidget {
  const MetricIcon(this.metric, {super.key, this.size = 20});

  final Metric metric;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _IconPainter(metric));
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.metric);

  final Metric metric;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..color = metric.track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = metric.track;
    void both(Path p) => canvas
      ..drawPath(p, fill)
      ..drawPath(p, line);
    switch (metric.key) {
      case 'energy':
        both(
          Path()..addPolygon(const [
            Offset(13, 2),
            Offset(4, 14),
            Offset(11, 14),
            Offset(10, 22),
            Offset(19, 10),
            Offset(12, 10),
          ], true),
        );
      case 'sleep':
        const r = Radius.circular(8.5);
        both(
          Path()
            ..moveTo(20, 14.5)
            ..arcToPoint(const Offset(9.5, 4), radius: r)
            ..arcToPoint(
              const Offset(20, 14.5),
              radius: r,
              largeArc: true,
              clockwise: false,
            )
            ..close(),
        );
      case 'soreness':
        canvas.drawPath(
          Path()..addPolygon(const [
            Offset(3, 12),
            Offset(7, 12),
            Offset(9.5, 6),
            Offset(14, 18),
            Offset(16.5, 12),
            Offset(21, 12),
          ], false),
          line,
        );
      default:
        canvas
          ..drawCircle(const Offset(12, 12), 9, line)
          ..drawPath(
            Path()
              ..moveTo(8.5, 14.5)
              ..cubicTo(8.5, 14.5, 9.7, 16.5, 12, 16.5)
              ..cubicTo(14.3, 16.5, 15.5, 14.5, 15.5, 14.5),
            line,
          )
          ..drawLine(const Offset(9, 9.5), const Offset(9, 10), line)
          ..drawLine(const Offset(15, 9.5), const Offset(15, 10), line);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.metric != metric;
}
