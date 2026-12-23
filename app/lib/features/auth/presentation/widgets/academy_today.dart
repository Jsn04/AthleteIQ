import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/sport_style.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/polling.dart';
import '../../../../core/utils/json.dart';
import '../../../squad/application/squad_providers.dart';
import '../../application/auth_providers.dart';
import '../../data/training_window.dart';

/// The academy's day, before anybody has said who they are. Counts only: no
/// names and no scores, because whoever holds the phone can see this.
class AcademyToday extends ConsumerStatefulWidget {
  const AcademyToday({super.key});

  @override
  ConsumerState<AcademyToday> createState() => _AcademyTodayState();
}

class _AcademyTodayState extends ConsumerState<AcademyToday> with Polling {
  @override
  void poll() {
    ref
      ..invalidate(rosterProvider)
      ..invalidate(todayProvider);
    // The clock on the training line moves too.
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    final roster = ref.watch(rosterProvider);
    final today = ref.watch(todayProvider);
    final done = ref.watch(checkinsProvider);
    if (me == null) return const SizedBox.shrink();
    final window = TrainingWindow.parse(me.sessionTime);
    final all = roster.value;
    final known = all != null && today.hasValue;
    final failed = !known && (roster.hasError || today.hasError);
    if (failed && window == null) return const SizedBox.shrink();

    final sports = <String, int>{};
    if (!me.isGym) {
      for (final a in all ?? const <Json>[]) {
        final s = '${a['sport'] ?? ''}'.trim();
        if (s.isNotEmpty) sports[s] = (sports[s] ?? 0) + 1;
      }
    }
    final most = sports.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final card = AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (known)
            _CheckedIn(
              done: all.where((a) => done.containsKey(norm(a['name']))).length,
              of: all.length,
              word: me.membersWord,
            )
          else if (!failed)
            const Shimmer(height: 62),
          if (known && most.length > 1) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                for (final e in most.take(4)) _Sport(e.key, e.value),
                if (most.length > 4)
                  Text(
                    '+${most.length - 4} more',
                    style: tx(13, Tw.gray500, height: 1.5),
                  ),
              ],
            ),
          ],
          if (window != null) ...[
            if (!failed) Divider(height: 33, color: Tw.gray700),
            _Training(window),
          ],
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Gap(12),
        const SectionLabel('Today at the academy'),
        const Gap(12),
        card,
      ],
    );
  }
}

/// One mark for each person, filled once they have checked in.
class _CheckedIn extends StatelessWidget {
  const _CheckedIn({required this.done, required this.of, required this.word});

  final int done;
  final int of;
  final String word;

  @override
  Widget build(BuildContext context) {
    if (of == 0) {
      return Text(
        'No $word yet. Create the first profile below.',
        style: tx(14.5, Tw.gray400, height: 1.45),
      );
    }
    return Semantics(
      label: '$done of $of $word checked in today',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Checked in today',
                  style: tx(15, Tw.ink, weight: semibold),
                ),
              ),
              Text.rich(
                TextSpan(
                  text: '$done',
                  children: [
                    TextSpan(
                      text: ' of $of',
                      style: tx(14, Tw.gray500, height: 1),
                    ),
                  ],
                ),
                style: score(28, Tw.ink),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OnSeen(
            duration: const Duration(milliseconds: 1200),
            builder: (_, t, _) => CustomPaint(
              size: const Size(double.infinity, 10),
              painter: _Marks(done, of, t, Tw.emerald500, Tw.gray700),
            ),
          ),
        ],
      ),
    );
  }
}

class _Marks extends CustomPainter {
  const _Marks(this.done, this.of, this.t, this.on, this.off);

  final int done;
  final int of;
  final double t;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    final round = Radius.circular(size.height / 2);
    void bar(double x, double wide, Color c) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, 0, wide, size.height), round),
      Paint()..color = c,
    );
    // Too many people for a mark each: one bar.
    if (of > 24) {
      bar(0, size.width, off);
      if (done > 0) {
        bar(0, (size.width * done / of * t).clamp(size.height, size.width), on);
      }
      return;
    }
    final gap = of > 14 ? 3.0 : 5.0;
    final wide = (size.width - gap * (of - 1)) / of;
    for (var i = 0; i < of; i++) {
      final x = i * (wide + gap);
      bar(x, wide, off);
      if (i >= done) continue;
      final filled = (t * done - i).clamp(0.0, 1.0);
      if (filled > 0) bar(x, wide, on.withValues(alpha: filled));
    }
  }

  @override
  bool shouldRepaint(_Marks old) =>
      old.t != t || old.done != done || old.of != of || old.off != off;
}

class _Sport extends StatelessWidget {
  const _Sport(this.name, this.count);

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(styleForSport(name).icon, size: 18, color: Tw.gray400),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          '$name  $count',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tx(13, Tw.gray400, height: 1.5),
        ),
      ),
    ],
  );
}

/// The usual training time on a line from morning to night, with now on it.
class _Training extends StatelessWidget {
  const _Training(this.window);

  final TrainingWindow window;

  static int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  @override
  Widget build(BuildContext context) {
    final from = _minutes(window.start);
    var to = _minutes(window.end);
    if (to <= from) to = 24 * 60;
    final now = _minutes(TimeOfDay.now());
    // Six in the morning to ten at night, or wider if training is.
    final first = from < 360 ? from : 360, last = to > 1320 ? to : 1320;
    String clock(int m) => MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: m ~/ 60 % 24, minute: m % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return Semantics(
      label: 'Usual training time, ${window.label(context)}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                now >= from && now < to ? 'Training time now' : 'Training time',
                style: tx(15, Tw.ink, weight: semibold),
              ),
              Text(window.label(context), style: tx(13.5, Tw.gray500)),
            ],
          ),
          const SizedBox(height: 12),
          OnSeen(
            duration: const Duration(milliseconds: 1200),
            builder: (_, t, _) => CustomPaint(
              size: const Size(double.infinity, 14),
              painter: _Day(
                first: first,
                last: last,
                from: from,
                to: to,
                now: now,
                t: t,
                ground: Tw.gray700,
                ink: Tw.ink,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final m in [first, last])
                Text(clock(m), style: tx(12, Tw.gray500, height: 1.3)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Day extends CustomPainter {
  const _Day({
    required this.first,
    required this.last,
    required this.from,
    required this.to,
    required this.now,
    required this.t,
    required this.ground,
    required this.ink,
  });

  final int first;
  final int last;
  final int from;
  final int to;
  final int now;
  final double t;
  final Color ground;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    double x(num m) => 7 + (size.width - 14) * (m - first) / (last - first);
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 6
      ..color = ground;
    canvas.drawLine(Offset(x(first), y), Offset(x(last), y), line);
    canvas.drawLine(
      Offset(x(from), y),
      Offset(x(from + (to - from) * t), y),
      line..color = Tw.indigo500,
    );
    if (now < first || now > last) return;
    final at = Offset(x(first + (now - first) * t), y);
    canvas
      ..drawCircle(at, 7, Paint()..color = ink)
      ..drawCircle(at, 3.4, Paint()..color = Tw.indigo500);
  }

  @override
  bool shouldRepaint(_Day old) =>
      old.t != t ||
      old.now != now ||
      old.from != from ||
      old.to != to ||
      old.ground != ground;
}
