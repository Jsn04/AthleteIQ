import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/kit.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/nav.dart';
import '../../auth/application/auth_providers.dart';
import '../application/performance_providers.dart';
import '../data/performance.dart';
import 'add_result.dart';
import 'picture_view.dart';

/// Whether an athlete is getting better, from what the coach has logged. A
/// coach can add to it. An athlete with nothing logged yet sees no card.
class PerformanceCard extends ConsumerStatefulWidget {
  const PerformanceCard(this.name, {super.key, this.coach = false});

  final String name;
  final bool coach;

  @override
  ConsumerState<PerformanceCard> createState() => _PerformanceCardState();
}

class _PerformanceCardState extends ConsumerState<PerformanceCard> {
  String? _metric;

  /// The result just added, until it is taken back or the page is left.
  ({Object id, String text})? _saved;

  Color _colour(Result r) => switch (r.direction) {
    'better' => Tw.emerald500,
    'worse' => Tw.rose500,
    _ => Tw.indigo500,
  };

  Color _ink(Result r) => switch (r.direction) {
    'better' => Tw.emerald400,
    'worse' => Tw.rose400,
    _ => Tw.indigo400,
  };

  Future<void> _add(Performance? all) async {
    if (!requireAccess(ref)) return;
    final got = await showAddResult(context, widget.name, [
      for (final r in all?.results ?? const <Result>[])
        if (!r.isRating) r,
    ]);
    if (got == null || !mounted) return;
    setState(() {
      _metric = got.metric;
      _saved = got.id == null ? null : (id: got.id!, text: got.text);
    });
    ref.invalidate(performanceProvider(widget.name));
  }

  Future<void> _undo() async {
    final me = ref.read(sessionProvider);
    final saved = _saved;
    if (me == null || saved == null) return;
    setState(() => _saved = null);
    try {
      await ref
          .read(performanceRepositoryProvider)
          .remove(me.academyId, saved.id);
      ref.invalidate(performanceProvider(widget.name));
    } catch (_) {
      if (mounted) setState(() => _saved = saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(performanceProvider(widget.name));
    final all = loaded.value;
    if (!widget.coach && (all == null || all.isEmpty)) {
      return const SizedBox.shrink();
    }
    final results = all?.results ?? const <Result>[];
    bool same(Result r) => r.metric.toLowerCase() == _metric?.toLowerCase();
    // Something measured says more than an opinion, so it opens first.
    final r =
        results.where(same).firstOrNull ??
        results.where((r) => !r.isRating).firstOrNull ??
        results.firstOrNull;
    final trained = all?.weeks.any((w) => w > 0) ?? false;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Performance management',
                      style: tx(18, Tw.ink, weight: bold, tracking: tight),
                    ),
                    Text(
                      widget.coach
                          ? 'Results, your notes and their check-ins'
                          : 'Your results and check-ins',
                      style: tx(13, Tw.gray500, height: 1.4),
                    ),
                  ],
                ),
              ),
              if (widget.coach && loaded.hasValue)
                AppButton(
                  'Add result',
                  icon: Icons.add_rounded,
                  onTap: () => _add(all),
                  fill: Tw.indigo600,
                ),
            ],
          ),
          if (_saved case final s?) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Saved ${s.text}',
                    style: tx(14, Tw.gray200, height: 1.4),
                  ),
                ),
                AppButton('Undo', onTap: _undo, colour: Tw.indigo400),
              ],
            ),
          ],
          if (!loaded.hasValue) ...[
            const SizedBox(height: 12),
            if (loaded.isLoading)
              Text('Loading results', style: tx(14, Tw.gray500))
            else
              Row(
                children: [
                  Expanded(
                    child: Text(
                      "Performance didn't load.",
                      style: tx(14, Tw.gray400),
                    ),
                  ),
                  AppButton(
                    'Try again',
                    onTap: () =>
                        ref.invalidate(performanceProvider(widget.name)),
                    colour: Tw.indigo400,
                  ),
                ],
              ),
          ] else ...[
            if (all?.picture case final p?) ...[
              const SizedBox(height: 16),
              PictureView(p),
            ],
          ],
          if (loaded.hasValue && r == null) ...[
            const SizedBox(height: 12),
            Text(
              'No results yet. Rate how they trained when you log a session, or add a time, weight or distance, and the change shows here.',
              style: tx(14, Tw.gray400, height: 1.5),
            ),
          ] else if (r != null) ...[
            if (results.length > 1) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in results)
                    Choice(
                      x.metric,
                      on: x == r,
                      onTap: () => setState(() => _metric = x.metric),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                if (r.direction case 'better' || 'worse') ...[
                  Icon(
                    r.direction == 'better'
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded,
                    color: _ink(r),
                    size: 28,
                  ),
                  const SizedBox(width: 9),
                ],
                Expanded(
                  child: Text(
                    r.headline,
                    style: tx(
                      24,
                      _ink(r),
                      weight: bold,
                      tracking: tight,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(r.change, style: tx(15, Tw.gray200, height: 1.4)),
            if (r.points.length > 1) ...[
              const SizedBox(height: 14),
              ResultLine(r, _colour(r), key: ValueKey(r.metric)),
            ],
          ],
          if (trained) ...[
            const SizedBox(height: 18),
            Divider(height: 1, color: Tw.gray700),
            const SizedBox(height: 16),
            Text('Sessions each week', style: tx(14, Tw.ink, weight: semibold)),
            const SizedBox(height: 10),
            _Weeks(all!.weeks),
          ],
        ],
      ),
    );
  }
}

/// One result over time. Up is always better, so a time counts down.
class ResultLine extends StatefulWidget {
  const ResultLine(this.result, this.colour, {super.key});

  final Result result;
  final Color colour;

  @override
  State<ResultLine> createState() => _ResultLineState();
}

class _ResultLineState extends State<ResultLine> {
  int? _picked;

  void _pick(double x, double width) {
    final n = widget.result.points.length;
    final to = ((x - 8) / (width - 16) * (n - 1)).round().clamp(0, n - 1);
    if (to == _picked) return;
    HapticFeedback.selectionClick();
    setState(() => _picked = to);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final at = _picked != null && _picked! < r.points.length
        ? r.points[_picked!]
        : null;
    final day = DateFormat('d MMM');
    return Semantics(
      label:
          '${r.metric}. ${r.points.map((p) => '${day.format(p.at)}: ${shownResult(p.value, r.unit)}').join(', ')}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  at == null
                      ? 'Best ${shownResult(r.best, r.unit)}'
                      : day.format(at.at),
                  style: tx(13.5, Tw.gray400, weight: semibold),
                ),
              ),
              if (at != null)
                Text(
                  shownResult(at.value, r.unit),
                  style: tx(15, Tw.ink, weight: bold),
                ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (_, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _pick(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _pick(d.localPosition.dx, box.maxWidth),
              child: OnSeen(
                builder: (_, t, _) => CustomPaint(
                  painter: _Line(r, widget.colour, t, _picked, Tw.gray700),
                  child: const SizedBox(height: 120, width: double.infinity),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(day.format(r.points.first.at), style: tx(12, Tw.gray500)),
              Text(day.format(r.points.last.at), style: tx(12, Tw.gray500)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends CustomPainter {
  _Line(this.r, this.colour, this.t, this.picked, this.grid);

  final Result r;
  final Color colour;
  final double t;
  final int? picked;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final p in r.points) p.value.toDouble()];
    var low = values.reduce((a, b) => a < b ? a : b);
    var high = values.reduce((a, b) => a > b ? a : b);
    if (r.isRating) (low, high) = (1, 5);
    // A flat line sits in the middle.
    if (high == low) (low, high) = (low - 1, high + 1);
    Offset at(int i) {
      var up = (values[i] - low) / (high - low);
      if (r.lowerIsBetter) up = 1 - up;
      return Offset(
        8 + i / (values.length - 1) * (size.width - 16),
        size.height - 12 - up * (size.height - 24),
      );
    }

    final faint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final y in [12.0, size.height / 2, size.height - 12]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), faint);
    }
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = at(i - 1), b = at(i), mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height))
      ..drawPath(
        Path.from(path)
          ..lineTo(at(values.length - 1).dx, size.height)
          ..lineTo(at(0).dx, size.height)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colour.withValues(alpha: .28),
              colour.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        path,
        Paint()
          ..color = colour
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3,
      );
    for (var i = 0; i < values.length; i++) {
      final on = i == (picked ?? values.length - 1);
      if (!on && values.length > 16) continue;
      if (on) {
        canvas.drawCircle(
          at(i),
          10,
          Paint()..color = colour.withValues(alpha: .25),
        );
      }
      canvas.drawCircle(at(i), on ? 5.5 : 3.5, Paint()..color = colour);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Line old) => true;
}

class _Weeks extends StatelessWidget {
  const _Weeks(this.weeks);

  final List<int> weeks;

  @override
  Widget build(BuildContext context) {
    final most = weeks.reduce((a, b) => a > b ? a : b);
    return Semantics(
      label:
          'Sessions in each of the last ${weeks.length} weeks: ${weeks.join(', ')}',
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, n) in weeks.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        n == 0 ? '' : '$n',
                        textScaler: TextScaler.noScaling,
                        style: tx(13, Tw.ink, weight: bold),
                      ),
                      const SizedBox(height: 4),
                      OnSeen(
                        builder: (_, t, _) => Container(
                          height: n == 0 ? 3 : 48 * n / most * t,
                          decoration: BoxDecoration(
                            color: n == 0
                                ? Tw.gray700
                                : i == weeks.length - 1
                                ? Tw.indigo500
                                : Tw.indigo500.withValues(alpha: .55),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${weeks.length - 1} weeks ago', style: tx(12, Tw.gray500)),
              Text('This week', style: tx(12, Tw.gray500)),
            ],
          ),
        ],
      ),
    );
  }
}
