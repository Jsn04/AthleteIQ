import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../../core/utils/json.dart';
import '../../../core/utils/whatsapp.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart' show said;
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';
import '../application/skating_plan.dart';
import 'skating_pdf.dart';
import 'skating_run.dart';

const _colours = [
  Tw.orange500,
  Tw.blue500,
  Tw.purple500,
  Tw.emerald500,
  Color(0xFFEAB308),
];

Future<void> openLesson([String? drill]) =>
    launchUrl(lessonUri(drill), mode: LaunchMode.inAppBrowserView);

/// A PDF to print or send. False when it could not be made.
Future<bool> sharePlan(Json plan, String academy, {bool week = false}) async {
  try {
    await Printing.sharePdf(
      bytes: await (week ? weekPdf : sessionPdf)(plan, academy: academy),
      filename: week
          ? 'Week_plan.pdf'
          : '${'${plan['session_title']}'.replaceAll(RegExp('[^A-Za-z0-9]+'), '_')}.pdf',
    );
    return true;
  } catch (_) {
    return false;
  }
}

class DrillPicture extends StatelessWidget {
  const DrillPicture(
    this.lesson, {
    super.key,
    this.width,
    this.height = 70,
    this.radius = 14,
  });

  final String lesson;
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: Image.asset(
      screenPicture(lesson),
      width: width,
      height: height,
      fit: BoxFit.cover,
      alignment: const Alignment(0, -.4),
      excludeFromSemantics: true,
      // A drill newer than this app has no picture here yet.
      errorBuilder: (_, _, _) => Container(
        width: width,
        height: height,
        color: Tw.gray850,
        child: Icon(Icons.view_in_ar_rounded, color: Tw.gray400),
      ),
    ),
  );
}

/// One skating session: pictures to tap, sets and rest at a glance, and a
/// drill can be swapped for another.
class SkatingSession extends ConsumerStatefulWidget {
  const SkatingSession({super.key, required this.plan, required this.onChange});

  final Json plan;
  final ValueChanged<Json> onChange;

  @override
  ConsumerState<SkatingSession> createState() => _SkatingSessionState();
}

class _SkatingSessionState extends ConsumerState<SkatingSession> {
  (int, int)? _open;
  bool _swapping = false, _printing = false;
  String? _error;

  Future<void> _swap(int block, int i, Json drill) async {
    setState(() {
      _swapping = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(squadRepositoryProvider)
          .swapDrill(
            drill,
            '${widget.plan['level']}',
            planLessons(widget.plan),
          );
      if (r['drill'] case final Json d) {
        widget.onChange(withDrill(widget.plan, block, i, d));
      } else {
        _error = said(r['message']) ?? 'No other drill fits here.';
      }
    } on ApiException {
      _error = 'That did not work. Check your connection and try again.';
    }
    if (mounted) setState(() => _swapping = false);
  }

  Future<void> _pdf() async {
    setState(() => _printing = true);
    final ok = await sharePlan(
      widget.plan,
      ref.read(sessionProvider)?.academyName ?? '',
    );
    if (!mounted) return;
    setState(() {
      _printing = false;
      _error = ok ? null : "The PDF couldn't be made. Try again.";
    });
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final blocks = jsonList(plan['blocks']);
    final changes = jsonList(plan['modifications']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(plan, blocks),
        for (final (bi, b) in blocks.indexed) ...[
          const SizedBox(height: 26),
          Row(
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: _colours[bi % _colours.length],
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '${b['name']}',
                  style: tx(17.5, Tw.ink, weight: bold, height: 1.25),
                ),
              ),
              Text(
                '${b['duration_min']} min',
                style: tx(14, Tw.gray400, weight: semibold),
              ),
            ],
          ),
          for (final (i, d) in jsonList(b['drills']).indexed) ...[
            const SizedBox(height: 10),
            _drill(d, bi, i),
          ],
        ],
        if (changes.isNotEmpty) ...[
          const SizedBox(height: 26),
          const SectionLabel('Who does something different'),
          const SizedBox(height: 10),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, c) in changes.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Text(
                    '${c['athlete_name']}',
                    style: tx(15, Tw.ink, weight: semibold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${c['modification']}',
                    style: tx(14, Tw.gray400, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _head(Json plan, List<Json> blocks) => Stage(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${plan['session_title']}',
          style: tx(
            22,
            Colors.white,
            weight: bold,
            tracking: tight,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${levelName(plan['level'])}, ${planMinutes(plan)} minutes',
          style: tx(14.5, Stage.muted),
        ),
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final (i, b) in blocks.indexed)
                Expanded(
                  flex: (b['duration_min'] as num).ceil().clamp(1, 999),
                  child: Container(
                    height: 9,
                    margin: EdgeInsets.only(left: i == 0 ? 0 : 4),
                    decoration: BoxDecoration(
                      color: _colours[i % _colours.length],
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (said(plan['warning']) case final warning?)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              warning,
              style: tx(14, Stage.risk('yellow'), height: 1.45),
            ),
          ),
        const SizedBox(height: 18),
        AppButton(
          'Start session',
          icon: Icons.play_arrow_rounded,
          onTap: () => SkatingRun.open(context, plan),
          fill: Tw.indigo600,
          wide: true,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: AppButton(
                'PDF',
                icon: Icons.picture_as_pdf_rounded,
                onTap: _pdf,
                busy: _printing,
                colour: Colors.white,
                fill: Stage.track,
                wide: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                'WhatsApp',
                icon: Icons.send_rounded,
                onTap: () => openWhatsApp(skatingMessage(plan)),
                colour: Colors.white,
                fill: Stage.track,
                wide: true,
              ),
            ),
          ],
        ),
        if (_error != null) ...[const SizedBox(height: 14), FormError(_error!)],
      ],
    ),
  );

  Widget _drill(Json d, int bi, int i) {
    final key = planShows(d);
    if (key == null) {
      return AppCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${d['name']}',
                    style: tx(15.5, Tw.ink, weight: semibold, height: 1.3),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${d['setup']}',
                    style: tx(13.5, Tw.gray400, height: 1.45),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text('${d['duration_min']} min', style: tx(13, Tw.gray400)),
          ],
        ),
      );
    }
    final open = _open == (bi, i);
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => setState(() => _open = open ? null : (bi, i)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DrillPicture(key, width: 84),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${d['name']}',
                      style: tx(15.5, Tw.ink, weight: semibold, height: 1.3),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isGame(d) ? 'Game' : dose(d),
                      style: tx(
                        13.5,
                        Tw.indigo400,
                        weight: semibold,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text('${d['duration_min']} min', style: tx(13, Tw.gray400)),
                  ],
                ),
              ),
              Icon(
                open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                color: Tw.gray400,
              ),
            ],
          ),
          if (open) ..._details(d, key, bi, i),
        ],
      ),
    );
  }

  List<Widget> _details(Json d, String key, int bi, int i) => [
    const SizedBox(height: 14),
    DrillPicture(key, height: 190, radius: 16),
    const SizedBox(height: 12),
    Text('${d['setup']}', style: tx(14, Tw.gray400, height: 1.5)),
    if (said(d['safety']) case final safety?)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(safety, style: tx(14, Tw.amber400, height: 1.45)),
      ),
    if (d['lesson'] == null)
      Padding(
        padding: const EdgeInsets.only(top: 9),
        child: Text(
          'Say: ${d['coaching_cue']}',
          style: tx(14, Tw.ink, height: 1.5),
        ),
      ),
    for (final f in jsonList(d['fix']))
      Padding(
        padding: const EdgeInsets.only(top: 9),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${f['see']}: ',
                style: tx(14, Tw.ink, weight: semibold, height: 1.5),
              ),
              TextSpan(
                text: '${f['do']}',
                style: tx(14, Tw.gray400, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    const SizedBox(height: 14),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (!isGame(d))
          AppButton(
            d['lesson'] == null ? 'Technique in 3D' : 'Watch in 3D',
            icon: Icons.view_in_ar_rounded,
            onTap: () => openLesson(key),
            fill: Tw.indigo600,
          ),
        AppButton(
          isGame(d)
              ? 'Another game'
              : d['lesson'] == null
              ? 'Swap'
              : 'Swap drill',
          icon: Icons.swap_horiz_rounded,
          onTap: () => _swap(bi, i, d),
          busy: _swapping,
          fill: Tw.gray850,
        ),
      ],
    ),
  ];
}

/// Monday to Sunday. Tap a day to see its sessions.
class SkatingWeek extends StatefulWidget {
  const SkatingWeek({super.key, required this.week, required this.onChange});

  final Json week;
  final ValueChanged<Json> onChange;

  @override
  State<SkatingWeek> createState() => _SkatingWeekState();
}

class _SkatingWeekState extends State<SkatingWeek> {
  late int _day = jsonList(widget.week['days'])
      .indexWhere((d) => jsonList(d['sessions']).isNotEmpty)
      .clamp(0, 6);

  @override
  Widget build(BuildContext context) {
    final days = jsonList(widget.week['days']);
    final today = days[_day];
    final sessions = jsonList(today['sessions']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [for (final (i, d) in days.indexed) _row(d, i)],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '${widget.week['note']}',
          style: tx(13.5, Tw.gray400, height: 1.5),
        ),
        const SizedBox(height: 26),
        Text(
          '${today['day']}',
          style: tx(22, Tw.ink, weight: bold, tracking: tight),
        ),
        const SizedBox(height: 12),
        if (sessions.isEmpty)
          Text(
            today['race'] == true
                ? 'Race day. No training.'
                : 'Nothing planned. Rest is part of training.',
            style: tx(15, Tw.gray400, height: 1.5),
          ),
        for (final (i, s) in sessions.indexed) ...[
          if (i > 0) const SizedBox(height: 30),
          SkatingSession(
            key: ValueKey('$_day-${s['kind']}'),
            plan: s,
            onChange: (p) =>
                widget.onChange(withSession(widget.week, _day, i, p)),
          ),
        ],
      ],
    );
  }

  Widget _row(Json d, int i) {
    final on = i == _day;
    final sessions = jsonList(d['sessions']);
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _day = i),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: on ? Tw.indigo600.withValues(alpha: .16) : null,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                // Large text makes the longest day smaller, not broken in two.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${d['day']}',
                    maxLines: 1,
                    style: tx(15, Tw.ink, weight: on ? bold : semibold),
                  ),
                ),
              ),
              Expanded(
                flex: 6,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (d['race'] == true)
                      Tag('Race', colour: Tw.rose400, dot: true),
                    for (final s in sessions)
                      Tag(
                        '${s['kind'] == 'off' ? 'Off skates' : 'Skating'} ${planMinutes(s)} min',
                        colour: s['kind'] == 'off'
                            ? Tw.emerald400
                            : Tw.indigo400,
                      ),
                    if (sessions.isEmpty && d['race'] != true)
                      Text('Rest', style: tx(14, Tw.gray500)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
