import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/polling.dart';
import '../../../core/ui/stage.dart';
import '../../../core/ui/tab_shell.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/motion.dart' show PressScale, stillness;
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../../gym/presentation/widgets/gym_parts.dart';
import '../../messages/application/messages_providers.dart';
import '../../messages/presentation/chat_panel.dart';
import '../../profile/data/athlete_profile.dart';
import '../application/athlete_providers.dart';
import '../data/plain_words.dart';
import 'widgets/athlete_cards.dart';
import 'widgets/metric_sheet.dart';

/// An athlete's or gym member's first tab: how ready they are today, what
/// went into it, and the one thing left to do.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> with Polling {
  static const _progress = 1, _mindLab = 2;

  String get _name => ref.read(sessionProvider)?.athleteName ?? '';

  @override
  void poll() {
    refreshAthlete(ref, _name);
    ref.invalidate(threadProvider(_name));
  }

  Future<void> _refresh() async {
    poll();
    await ref.read(historyProvider(_name).future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final name = me.athleteName;
    final loaded = ref.watch(historyProvider(name));
    final insight = ref.watch(insightProvider(name)).value;
    final risk = ref.watch(riskProvider(name)).value;
    final record = ref.watch(recordProvider(name)).value;
    final vitals = ref.watch(vitalsDoneProvider(name)).value ?? false;

    final past = CheckinHistory.of(loaded.value ?? const []);
    final latest = past.today ?? past.before.firstOrNull;
    final log = [
      for (final r in loaded.value ?? const <Json>[])
        if (r['logged_by'] == 'trainer') r,
    ].firstOrNull;
    final unread = ref.watch(unreadCountProvider);

    final ready = readinessOf(insight);

    return AppPage(
      badge: ready == null
          ? null
          : Semantics(
              label: 'Ready to train: $ready out of 100',
              excludeSemantics: true,
              child: Dial(
                value: ready,
                colour: Tw.riskFill(readyLevel(ready)),
                size: 38,
                stroke: 3.5,
                still: true,
                child: Text(
                  '$ready',
                  textScaler: TextScaler.noScaling,
                  style: score(16, Tw.ink),
                ),
              ),
            ),
      badgeAfter: 240,
      title: '${_hello()}, ${Fmt.firstName(name)}',
      sub: [
        DateFormat('EEEE d MMMM').format(DateTime.now()),
        if (me.sport.isNotEmpty && !me.isGym) me.sport,
      ].join('  ·  '),
      actions: [
        RoundIcon(
          Icons.chat_bubble_outline_rounded,
          label: 'Messages',
          badge: unread,
          onTap: () async {
            await showChat(context, name);
            if (mounted) ref.invalidate(threadProvider(name));
          },
        ),
      ],
      onRefresh: _refresh,
      children: [
        if (!loaded.hasValue)
          loaded.hasError && !loaded.isLoading
              ? LoadFailed(onRetry: _refresh)
              : const PageSkeleton()
        else ...[
          _Ready(
            insight: insight,
            risk: risk,
            answers: latest,
            checkedIn: past.today != null,
            everCheckedIn: latest != null,
            staff: me.staffWord,
          ),
          const Gap(12),
          if (latest != null) ...[
            _Answers(
              latest,
              today: past.today != null,
              onOpen: (m) =>
                  showMetric(context, m, [?past.today, ...past.before]),
            ),
            const Gap(12),
          ],
          _Week(past),
          const Gap(12),
          if (record != null && AthleteProfile.of(record).completion < 1) ...[
            _finish(AthleteProfile.of(record)),
            const Gap(12),
          ],
          PairGrid(
            children: [
              _Door(
                icon: Icons.monitor_heart_outlined,
                colour: Tw.rose500,
                title: 'Vitals scan',
                text: vitals ? 'Done today' : '30 seconds',
                done: vitals,
                onTap: () async {
                  await context.push(AppRoutes.vitals);
                  if (mounted) ref.invalidate(vitalsDoneProvider(name));
                },
              ),
              _Door(
                icon: Icons.self_improvement_rounded,
                colour: Tw.purple500,
                title: 'MindLab',
                text: 'Focus and recover',
                onTap: () => TabShell.go(context, _mindLab),
              ),
            ],
          ),
          if (log != null) ...[const Gap(12), LastSession(log)],
          if (risk != null) ...[
            const Gap(12),
            InjuryPrediction(
              risk,
              title: me.isGym ? 'Recovery risk' : 'Injury risk',
            ),
          ],
          if (latest != null) ...[
            const Gap(16),
            QuietButton(
              'See your progress',
              icon: Icons.show_chart_rounded,
              onTap: () => TabShell.go(context, _progress),
            ),
          ],
        ],
      ],
    );
  }

  static String _hello() => switch (DateTime.now().hour) {
    < 12 => 'Morning',
    < 17 => 'Afternoon',
    _ => 'Evening',
  };

  Widget _finish(AthleteProfile profile) => AppCard(
    padding: const EdgeInsets.all(16),
    onTap: () => context.push(AppRoutes.editProfile),
    child: Row(
      children: [
        Dial(
          value: profile.completion * 100,
          colour: Tw.indigo500,
          size: 48,
          stroke: 5,
          child: Text(
            '${(profile.completion * 100).round()}',
            style: score(17, Tw.ink),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Finish your profile',
                style: tx(15, Tw.ink, weight: semibold, height: 1.3),
              ),
              const SizedBox(height: 2),
              Text(
                'Next: ${profile.missing.first.toLowerCase()}',
                style: tx(13, Tw.gray500),
              ),
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: Tw.gray600),
      ],
    ),
  );
}

/// The big dial, the verdict in words, and what the coach's assistant says.
class _Ready extends StatelessWidget {
  const _Ready({
    required this.insight,
    required this.risk,
    required this.answers,
    required this.checkedIn,
    required this.everCheckedIn,
    required this.staff,
  });

  final Json? insight;
  final Json? risk;

  /// The latest check-in.
  final Json? answers;
  final bool checkedIn;
  final bool everCheckedIn;
  final String staff;

  @override
  Widget build(BuildContext context) {
    final value = readinessOf(insight);
    final level = readyLevel(value);
    final colour = value == null ? const Color(0xFF818CF8) : Stage.risk(level);
    final advice = said(insight?['athlete_advice']);
    // Older answers came without advice, and their message was a slogan.
    final message = advice != null
        ? said(insight?['athlete_message'])
        : answers == null
        ? null
        : plainSummary(answers!, today: checkedIn);
    final todo = answers == null ? null : adviceFor(insight, risk, answers);
    final word = switch (Tw.riskKey(level)) {
      _ when value == null =>
        everCheckedIn
            ? 'Working out your score'
            : 'Your first score is one check-in away',
      'green' => 'Good to go today',
      'yellow' => 'Take it a little easier',
      'red' => 'Recovery comes first',
      _ => 'Your score today',
    };
    return Stage(
      light: colour,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Text(
              'Ready to train',
              style: tx(15, Stage.muted, weight: semibold),
            ),
          ),
          const SizedBox(height: 10),
          Semantics(
            label: value == null
                ? 'Ready to train: no score yet'
                : 'Ready to train: $value out of 100',
            excludeSemantics: true,
            child: Dial(
              value: value,
              colour: colour,
              size: 184,
              stroke: 14,
              track: Stage.track,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Figure(value ?? '–', style: score(76, Colors.white)),
                  Text(
                    'out of 100',
                    textScaler: TextScaler.noScaling,
                    style: tx(13, Stage.muted, weight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            word,
            textAlign: TextAlign.center,
            style: tx(
              21,
              Colors.white,
              weight: bold,
              tracking: tight,
              height: 1.3,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: tx(15, Colors.white.withValues(alpha: .82), height: 1.5),
            ),
          ],
          if (todo != null) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 15),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    checkedIn ? 'What to do today' : 'What to do next',
                    style: tx(13, colour, weight: semibold, height: 1.4),
                  ),
                  const SizedBox(height: 4),
                  Text(todo, style: tx(15.5, Colors.white, height: 1.45)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (checkedIn)
            Tag(
              'Checked in today',
              colour: const Color(0xFF34D399),
              icon: Icons.check_circle_rounded,
              fill: const Color(0x2634D399),
            )
          else
            AppButton(
              'Check in now',
              icon: Icons.bolt_rounded,
              onTap: () => context.push(AppRoutes.checkIn),
              fill: Tw.indigo600,
              wide: true,
            ),
        ],
      ),
    );
  }
}

/// The four answers behind the score, each with its number and what it means.
class _Answers extends StatelessWidget {
  const _Answers(this.row, {required this.today, required this.onOpen});

  final Json row;
  final bool today;
  final void Function(Metric) onOpen;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              const Expanded(child: Label('How you feel', size: 12)),
              Text(
                today ? 'Today' : Fmt.ago(rowTime(row)),
                style: tx(12.5, Tw.gray500),
              ),
            ],
          ),
        ),
        for (final m in Metric.all) _one(m, (row[m.key] as num?)?.round()),
      ],
    ),
  );

  Widget _one(Metric m, int? value) => PressScale(
    onTap: () => onOpen(m),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 0, 0),
      child: Semantics(
        button: true,
        onTap: () => onOpen(m),
        label:
            '${m.label}, ${value == null ? 'no answer' : '$value out of 10, ${m.wordFor(value)}'}',
        excludeSemantics: true,
        child: Row(
          children: [
            MetricIcon(m, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      Text(m.label, style: tx(14.5, Tw.gray400, height: 1.4)),
                      Text(
                        value == null ? 'No answer' : m.wordFor(value),
                        style: tx(14.5, Tw.ink, weight: semibold, height: 1.4),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  GrowBar(value: (value ?? 0) / 10, colour: m.track),
                ],
              ),
            ),
            SizedBox(
              width: 42,
              child: Text(
                '${value ?? '–'}',
                textAlign: TextAlign.right,
                textScaler: TextScaler.noScaling,
                style: score(28, Tw.ink),
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: Tw.gray600),
          ],
        ),
      ),
    ),
  );
}

/// The last seven days, one mark each, and the run of days so far. A tap on
/// a day opens what was answered.
class _Week extends StatefulWidget {
  const _Week(this.past);

  final CheckinHistory past;

  @override
  State<_Week> createState() => _WeekState();
}

class _WeekState extends State<_Week> {
  /// The day whose answers are open.
  DateTime? _open;

  @override
  Widget build(BuildContext context) {
    final past = widget.past;
    final now = DateTime.now();
    final days = [
      for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
    ];
    // The newest answer of a day wins.
    final done = {
      for (final r in [?past.today, ...past.before].reversed)
        if (rowTime(r) case final t?) DateTime(t.year, t.month, t.day): r,
    };
    final answers = _open == null ? null : _day(_open!, done[_open]);
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                size: 22,
                color: past.streak > 0 ? Tw.orange500 : Tw.gray600,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  past.streak > 0
                      ? '${past.streak} ${past.streak == 1 ? 'day' : 'days'} in a row'
                      : 'Start a streak today',
                  style: tx(15, Tw.ink, weight: bold, height: 1.3),
                ),
              ),
              Text('Last 7 days', style: tx(12.5, Tw.gray500)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (final (i, d) in days.indexed)
                Expanded(
                  child: PressScale(
                    scale: .9,
                    onTap: () => setState(() => _open = _open == d ? null : d),
                    child: Semantics(
                      button: true,
                      selected: _open == d,
                      label:
                          '${DateFormat('EEEE').format(d)}, ${done.containsKey(d) ? 'checked in' : 'no check-in'}',
                      excludeSemantics: true,
                      child: Column(
                        children: [
                          OnSeen(
                            duration: Duration(milliseconds: 420 + i * 110),
                            builder: (_, t, _) {
                              final on = done.containsKey(d);
                              final last = i == days.length - 1;
                              return Transform.scale(
                                scale: on ? .6 + .4 * t : 1,
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: on ? Tw.emerald500 : Tw.gray850,
                                    border: _open == d
                                        ? Border.all(color: Tw.ink, width: 2.4)
                                        : last && !on
                                        ? Border.all(
                                            color: Tw.indigo500,
                                            width: 1.6,
                                          )
                                        : null,
                                  ),
                                  child: on
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 19,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 6),
                          Text(
                            DateFormat('EEEEE').format(d),
                            style: tx(12, Tw.gray500, weight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (stillness(context))
            ?answers
          else
            AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: answers ?? const SizedBox(width: double.infinity),
            ),
        ],
      ),
    );
  }

  Widget _day(DateTime day, Json? row) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          DateFormat('EEEE d MMMM').format(day),
          style: tx(14, Tw.ink, weight: semibold),
        ),
        const SizedBox(height: 10),
        if (row == null)
          Text('No check-in that day', style: tx(14, Tw.gray500))
        else
          Row(
            children: [
              for (final m in Metric.all)
                Expanded(
                  child: Column(
                    children: [
                      MetricIcon(m, size: 20),
                      const SizedBox(height: 6),
                      Text(
                        '${row[m.key] ?? '–'}',
                        textScaler: TextScaler.noScaling,
                        style: score(26, Tw.ink),
                      ),
                      FittedBox(
                        child: Text(m.label, style: tx(12, Tw.gray500)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}

/// A square that opens another part of the app.
class _Door extends StatelessWidget {
  const _Door({
    required this.icon,
    required this.colour,
    required this.title,
    required this.text,
    required this.onTap,
    this.done = false,
  });

  final IconData icon;
  final Color colour;
  final String title;
  final String text;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(16),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: colour.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 23, color: colour),
            ),
            const Spacer(),
            Icon(
              done ? Icons.check_circle_rounded : Icons.arrow_outward_rounded,
              size: 18,
              color: done ? Tw.emerald500 : Tw.gray600,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(title, style: tx(15, Tw.ink, weight: bold, height: 1.3)),
        const SizedBox(height: 2),
        Text(text, style: tx(12.5, Tw.gray500, height: 1.4)),
      ],
    ),
  );
}

/// Whether [me] still has today's check-in to do.
bool needsCheckin(WidgetRef ref, Session me) =>
    CheckinHistory.of(
      ref.read(historyProvider(me.athleteName)).value ?? const [],
    ).today ==
    null;
