import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/ui/nav.dart';
import '../../../core/ui/polling.dart';
import '../../../core/ui/score_ring.dart';
import '../../../core/ui/stage.dart';
import '../../../core/ui/trend_chart.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/motion.dart' show PressScale;
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/data/plain_words.dart';
import '../../athlete/data/term_meaning.dart';
import '../../athlete/presentation/weekly_report_screen.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../athlete/presentation/widgets/member_cards.dart';
import '../../athlete/presentation/widgets/metric_sheet.dart';
import '../../auth/application/auth_providers.dart';
import '../../checkin/presentation/widgets/chips.dart' show DropIn;
import '../../gym/presentation/widgets/gym_log_modal.dart';
import '../../gym/presentation/widgets/gym_parts.dart';
import '../../performance/application/performance_providers.dart';
import '../../performance/presentation/performance_card.dart';
import '../../sessions/presentation/bulk_log_modal.dart';
import '../application/squad_providers.dart';
import 'widgets/contacts_card.dart';
import 'widgets/injury_modal.dart';
import 'widgets/profile_charts.dart';
import 'widgets/reset_password.dart';

/// Everything the coach knows about one athlete, in four parts.
class AthleteProfileScreen extends ConsumerStatefulWidget {
  const AthleteProfileScreen({super.key, required this.name});

  final String name;

  @override
  ConsumerState<AthleteProfileScreen> createState() =>
      _AthleteProfileScreenState();
}

const _ranges = {'7 days': 7, '14 days': 14, '30 days': 30, 'All': 999};

class _AthleteProfileScreenState extends ConsumerState<AthleteProfileScreen>
    with Polling {
  int _part = 0;
  String _range = '7 days';
  bool _model = false;
  bool _all = false;

  /// Whether the ring flew in from this athlete's card, already full.
  late final _flown = ScoreRing.opened.value == widget.name;

  String get _name => widget.name;

  @override
  void poll() {
    refreshAthlete(ref, _name);
    ref
      ..invalidate(trainingLogsProvider(_name))
      ..invalidate(attendanceLogProvider(_name))
      ..invalidate(performanceProvider(_name));
  }

  /// Has the server work its answers out again, rather than repeat them.
  Future<void> _refresh() async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    await ref
        .read(squadRepositoryProvider)
        .forget(me.academyId, _name)
        .catchError((_) {});
    if (!mounted) return;
    poll();
    await ref.read(historyProvider(_name).future).then((_) {}, onError: (_) {});
  }

  Future<void> _logSession(bool gym) async {
    if (!requireAccess(ref)) return;
    gym
        ? await showGymLog(context, _name)
        : await showBulkLog(context, [
            {'name': _name},
          ]);
    if (mounted) poll();
  }

  Future<void> _logInjury() async {
    if (requireAccess(ref)) await showInjuryLog(context, _name);
  }

  Future<void> _setStatus(Json injury, String status) async {
    try {
      await ref.read(squadRepositoryProvider).setInjuryStatus(injury, status);
      ref.invalidate(injuriesProvider(_name));
    } catch (_) {
      if (mounted) {
        await say(context, "That didn't save. Check your connection.");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gym = ref.watch(sessionProvider.select((s) => s?.isGym ?? false));
    final loaded = ref.watch(historyProvider(_name));
    final insight = ref.watch(insightProvider(_name)).value;
    final risk = ref.watch(riskProvider(_name)).value;
    final recorded = ref.watch(recordProvider(_name));
    final record = recorded.value;
    final injuries = ref.watch(injuriesProvider(_name)).value ?? const [];
    final attendance =
        ref.watch(attendanceLogProvider(_name)).value ?? const [];

    final all = loaded.value ?? const <Json>[];
    // A gym's sessions share the table with its members' own check-ins.
    final history = [
      for (final c in all)
        if (c['logged_by'] == null) c,
    ];
    final logs = gym
        ? [
            for (final c in all)
              if (c['logged_by'] == 'trainer') c,
          ]
        : ref.watch(trainingLogsProvider(_name)).value ?? const [];
    final sport = '${record?['sport'] ?? ''}';

    final ready = readinessOf(insight);

    return AppPage(
      title: _name,
      badge: ready == null ? null : _small(ready),
      sub: [
        gym || sport.isEmpty ? (gym ? 'Member' : 'Athlete') : sport,
        if (record?['age'] != null) '${record!['age']} years',
        if (loaded.hasValue)
          '${history.length} check-in${history.length == 1 ? '' : 's'}',
      ].join('  ·  '),
      about: _name,
      onRefresh: _refresh,
      children: [
        // Here before the rest has loaded, so the ring has somewhere to land.
        Settled(child: _hero(gym, insight, logs, history)),
        const Gap(12),
        if (!loaded.hasValue)
          loaded.hasError && !loaded.isLoading
              ? LoadFailed(onRetry: _refresh)
              : const PageSkeleton()
        else ...[
          _actions(gym),
          const Gap(18),
          if (MediaQuery.sizeOf(context).width < 350 ||
              MediaQuery.textScalerOf(context).scale(14) > 17)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, label) in [
                  'Now',
                  'Trends',
                  'History',
                  'Injuries',
                ].indexed)
                  Choice(
                    label,
                    on: _part == i,
                    onTap: () => setState(() => _part = i),
                  ),
              ],
            )
          else
            GlideBar(
              options: const ['Now', 'Trends', 'History', 'Injuries'],
              picked: _part,
              onPick: (i) => setState(() => _part = i),
            ),
          const Gap(14),
          ...switch (_part) {
            0 => [
              if (record != null) MedicalNote(record),
              ..._now(gym, insight, risk, history, logs, recorded),
            ],
            1 => [
              PerformanceCard(_name, coach: true),
              const Gap(18),
              ..._trends(history),
            ],
            2 => _past(gym, logs, history, attendance),
            _ => _hurt(injuries),
          },
        ],
      ],
    );
  }

  Widget _small(num ready) => Semantics(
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
  );

  Widget _hero(bool gym, Json? insight, List<Json> logs, List<Json> history) {
    final metrics = insight?['metrics'] as Map?;
    final value = readinessOf(insight);
    final level = readyLevel(value);
    final colour = Stage.risk(level);
    final (word, icon) = switch (level) {
      'green' => ('Good to go', Icons.check_circle_outline_rounded),
      'yellow' => ('Go easier', Icons.tune_rounded),
      'red' => ('Rest', Icons.bedtime_outlined),
      _ => ('No score yet', Icons.help_outline_rounded),
    };
    final trend = metrics?['readiness_trend'];
    return Stage(
      light: colour,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 18,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                label: value == null
                    ? 'Ready to train: no score yet'
                    : 'Ready to train: $value out of 100',
                child: ScoreRing(
                  name: _name,
                  value: value,
                  colour: colour,
                  size: 112,
                  stroke: 10,
                  figure: 42,
                  ink: Colors.white,
                  track: Stage.track,
                  still: _flown,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ready to train', style: tx(13, Stage.muted)),
                  const Gap(4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: colour, size: 22),
                      const SizedBox(width: 6),
                      Text(word, style: tx(21, Colors.white, weight: bold)),
                    ],
                  ),
                  Text(
                    readyMeaning(level) ?? 'Waiting for data',
                    style: tx(13, Stage.muted, height: 1.5),
                  ),
                ],
              ),
            ],
          ),
          const Gap(14),
          ReadinessSpark(trend is List ? trend : const [], history: history),
          if (gym) ...[
            const Gap(8),
            Text(
              '${weekMinutes(logs)} minutes this week',
              style: tx(15, Colors.white, weight: semibold),
            ),
          ],
        ],
      ),
    );
  }

  Widget _actions(bool gym) => Row(
    children: [
      for (final (i, (icon, label, colour, tap)) in [
        (
          gym ? Icons.fitness_center_rounded : Icons.timer_outlined,
          'Log session',
          Tw.emerald500,
          () => _logSession(gym),
        ),
        (Icons.healing_rounded, 'Log injury', Tw.rose500, _logInjury),
        (
          Icons.assessment_outlined,
          'Weekly report',
          Tw.indigo500,
          () => showWeeklyReport(context, _name),
        ),
      ].indexed) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: PressScale(
              scale: .95,
              onTap: tap,
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 14,
                ),
                child: Column(
                  children: [
                    Icon(icon, size: 24, color: colour),
                    const SizedBox(height: 8),
                    FittedBox(
                      child: Text(
                        label,
                        style: tx(13, Tw.gray200, weight: semibold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );

  // ── now ───────────────────────────────────────────────────────────────

  List<Widget> _now(
    bool gym,
    Json? insight,
    Json? risk,
    List<Json> history,
    List<Json> logs,
    AsyncValue<Json?> record,
  ) {
    final metrics = insight?['metrics'] as Map?;
    final last = history.firstOrNull;
    final at = last == null ? null : rowTime(last);
    final now = DateTime.now();
    final fresh =
        at != null &&
        DateTime(at.year, at.month, at.day) ==
            DateTime(now.year, now.month, now.day);
    // The assistant's own words, or the check-in in plain ones.
    final noticed =
        said(insight?['insight']) ??
        (last == null
            ? null
            : plainSummary(last, who: Fmt.firstName(_name), today: fresh));
    final todo = adviceFor(insight, risk, last, coach: true);
    final verdict = said(risk?['verdict']);
    final value = risk?['injury_risk_score'] as num?;
    final level = Tw.riskKey(risk?['risk_level'] as String?);
    final word = switch (level) {
      'green' => 'Low',
      'yellow' => 'Moderate',
      'red' => 'High',
      _ => 'Not known yet',
    };
    final signals = risk?['signals'];
    final chips = <String>{};
    if (signals is List) {
      for (final signal in signals) {
        final s = '$signal'.toLowerCase();
        if (s.contains('soreness')) {
          chips.add('Soreness');
        } else if (s.contains('sleep')) {
          chips.add('Sleep');
        } else if (s.contains('hrv') || s.contains('heart rate')) {
          chips.add('Vitals');
        } else if (s.contains('load') ||
            s.contains('training') ||
            s.contains('session')) {
          chips.add('Training load');
        } else if (s.contains('pain') || s.contains('gait')) {
          chips.add('Pain or movement');
        } else if (s.contains('energy') || s.contains('fatigue')) {
          chips.add('Energy');
        } else if (s.contains('mood')) {
          chips.add('Mood');
        }
      }
    }
    return [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Label(
              'What we noticed',
              size: 12,
              icon: Icons.insights_rounded,
            ),
            const Gap(8),
            Text(
              noticed ?? 'This fills in after the first check-in.',
              style: tx(
                15.5,
                noticed == null ? Tw.gray500 : Tw.ink,
                height: 1.5,
              ),
            ),
            if (todo != null) ...[
              const Gap(14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                decoration: BoxDecoration(
                  color: Tw.indigo500.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'What to do today',
                      style: tx(13, Tw.indigo400, weight: semibold),
                    ),
                    const Gap(3),
                    Text(todo, style: tx(15.5, Tw.ink, height: 1.45)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const Gap(12),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Label(
              'Injury risk',
              size: 12,
              icon: Icons.health_and_safety_outlined,
            ),
            const Gap(10),
            Text(
              value == null ? 'Not known yet' : '$word · $value/100',
              style: tx(
                21,
                Tw.risk(risk?['risk_level'] as String?, none: Tw.gray400),
                weight: bold,
              ),
            ),
            if (value != null) ...[
              if (riskMeaning(level) case final meaning?)
                Text(meaning, style: tx(14, Tw.gray400, height: 1.45)),
              RiskGauge(value),
              Row(
                children: [
                  for (final (label, colour) in [
                    ('Low', Tw.emerald500),
                    ('Moderate', Tw.amber500),
                    ('High', Tw.rose500),
                  ])
                    Expanded(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: tx(12, colour),
                      ),
                    ),
                ],
              ),
              if (verdict != null) ...[
                const Gap(12),
                Text(verdict, style: tx(14.5, Tw.gray300, height: 1.5)),
              ],
              if (chips.isNotEmpty) ...[
                const Gap(12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final chip in chips.take(3))
                      Tag(
                        chip,
                        colour: Tw.gray400,
                        icon: Icons.info_outline_rounded,
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
      const Gap(12),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Label(
              gym ? 'Weekly minutes' : 'Training load',
              size: 12,
              icon: Icons.fitness_center_rounded,
            ),
            const Gap(12),
            if (gym) ...[
              Figure(weekMinutes(logs), style: score(30, Tw.ink)),
              Text('Minutes this week', style: tx(13, Tw.gray400)),
            ] else
              LoadBand(
                risk?['acwr'] as num?,
                (risk?['metrics'] as Map?)?['load_bands'] ??
                    metrics?['load_bands'],
              ),
          ],
        ),
      ),
      const Gap(12),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Label(
              fresh ? 'Wellness check today' : 'Last wellness check',
              size: 12,
              icon: Icons.favorite_outline_rounded,
            ),
            const Gap(12),
            WellnessBars(
              history.isEmpty ? null : history.first,
              metrics?['usual_wellness'] as Map?,
              onOpen: (m) => showMetric(context, m, history),
            ),
          ],
        ),
      ),
      const Gap(12),
      ContactsCard(
        name: _name,
        gym: gym,
        record: record,
        onRetry: () => ref.invalidate(recordProvider(_name)),
      ),
      const Gap(16),
      if (record.value?['id'] case final Object id) ...[
        Group(
          title: 'Sign-in',
          children: [
            RowTile(
              'Reset password',
              icon: Icons.lock_reset_rounded,
              sub: 'If ${Fmt.firstName(_name)} forgot it',
              onTap: () => showResetPassword(context, _name, id),
            ),
          ],
        ),
        const Gap(12),
      ],
      Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 8),
          title: Text('Details', style: tx(15, Tw.gray400, weight: semibold)),
          children: [
            if (risk?['signals'] case final List signals)
              if (signals.isNotEmpty)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Label('Risk reasons', size: 12),
                      for (final signal in signals)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: SignalText(Fmt.prose(signal)),
                        ),
                    ],
                  ),
                ),
            if (insight != null) _Baseline(insight),
            if (insight?['deviations'] case final Map off
                when off['hrv'] is Map)
              _Vitals(off),
            if (risk?['ml_risk_score'] != null) _experimental(risk!),
          ],
        ),
      ),
    ];
  }

  /// Off by default and grey, so nobody takes it for the score above it.
  Widget _experimental(Json risk) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        expanded: _model,
        child: QuietButton(
          _model ? 'Hide the test model' : 'Show the test model',
          icon: Icons.science_outlined,
          onTap: () => setState(() => _model = !_model),
        ),
      ),
      if (_model)
        DropIn(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: AppCard(
              dashed: true,
              colour: Colors.transparent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Label('Machine-learning risk')),
                      Tag('Experimental', colour: Tw.gray500, fill: Tw.gray850),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${risk['ml_risk_score']}/100',
                    style: score(34, Tw.gray300),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'The chance of an injury in the next 7 days, from a model trained on simulated data. It has not been tested on real injuries, so go by the injury risk above.',
                    style: tx(13, Tw.gray500, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  // ── trends ────────────────────────────────────────────────────────────

  List<Widget> _trends(List<Json> history) {
    if (history.isEmpty) {
      return const [
        _Nothing(
          Icons.show_chart_rounded,
          'The lines start with their first check-in.',
        ),
      ];
    }
    final taken = history.take(_ranges[_range]!).toList();
    final rows = [
      for (final r in chartRows(taken)) {...r, 'readiness': _readiness(r)},
    ];
    Widget chart(String title, List<Series> series, {bool legend = true}) =>
        AppCard(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Label(title, size: 12),
              ),
              const SizedBox(height: 18),
              TrendChart(
                key: ValueKey('$title $_range'),
                rows: rows,
                height: 230,
                dots: rows.length <= 14,
                legend: legend,
                series: series,
              ),
            ],
          ),
        );
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final r in _ranges.keys)
            Choice(r, on: r == _range, onTap: () => setState(() => _range = r)),
        ],
      ),
      const Gap(14),
      chart('Overall wellness', const [
        Series('Wellness', 'readiness', Tw.indigo500, width: 3, filled: true),
      ], legend: false),
      const Gap(12),
      chart('What went into it', [
        for (final m in Metric.all) Series(m.label, m.key, m.track),
      ]),
      const Gap(12),
      AveragesCard(taken, days: taken.length),
    ];
  }

  num? _readiness(Json r) {
    final v = [r['energy'], r['sleep'], r['soreness'], r['mood']];
    if (v.any((x) => x is! num)) return null;
    final [e, s, so, m] = v.cast<num>();
    return double.parse(((e + s + (10 - so) + m) / 4).toStringAsFixed(1));
  }

  // ── history ───────────────────────────────────────────────────────────

  List<Widget> _past(
    bool gym,
    List<Json> logs,
    List<Json> history,
    List<Json> attendance,
  ) => [
    AppCard(child: HistoryStrip(history, attendance)),
    const Gap(16),
    const SectionLabel('Sessions'),
    const Gap(12),
    if (logs.isNotEmpty) ...[AppCard(child: SessionBars(logs)), const Gap(12)],
    if (logs.isEmpty)
      const _Nothing(Icons.timer_outlined, 'No sessions logged yet.')
    else if (gym)
      SessionHistory(logs, most: 10)
    else
      _Sessions(logs),
    const Gap(26),
    const SectionLabel('Attendance'),
    const Gap(12),
    if (attendance.isEmpty)
      const _Nothing(
        Icons.event_available_outlined,
        'Nobody has marked it yet.',
      )
    else
      _Attendance(attendance),
    const Gap(26),
    const SectionLabel('Check-ins'),
    const Gap(12),
    if (history.isEmpty)
      const _Nothing(Icons.bolt_rounded, 'No check-ins yet.')
    else
      RecentCheckins(history, most: _all ? history.length : 7),
    if (!_all && history.length > 7) ...[
      const Gap(12),
      QuietButton(
        'Show all ${history.length}',
        onTap: () => setState(() => _all = true),
      ),
    ],
  ];

  // ── injuries ──────────────────────────────────────────────────────────

  List<Widget> _hurt(List<Json> injuries) => [
    if (injuries.isEmpty)
      Empty(
        icon: Icons.verified_user_outlined,
        colour: Tw.emerald500,
        title: 'No injuries on record',
        text:
            'Log one here and it counts towards their risk until you clear it.',
        action: 'Log an injury',
        onTap: _logInjury,
      )
    else
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(
          children: [
            for (final (index, i) in injuries.indexed)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 20,
                      child: Column(
                        children: [
                          const Gap(20),
                          Icon(
                            Icons.circle,
                            size: 12,
                            color: statusColour(i['status']),
                          ),
                          if (index < injuries.length - 1)
                            Expanded(
                              child: Center(
                                child: Container(width: 2, color: Tw.gray700),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: InjuryTile(i, action: _injuryActions(i))),
                  ],
                ),
              ),
          ],
        ),
      ),
  ];

  Widget _injuryActions(Json i) => Wrap(
    spacing: 8,
    children: [
      for (final s in const ['active', 'recovering', 'cleared'])
        AppButton(
          capital(s),
          selected: i['status'] == s,
          onTap: i['status'] == s ? () {} : () => _setStatus(i, s),
          fill: i['status'] == s ? statusFill(s) : Tw.gray850,
        ),
    ],
  );
}

Color statusFill(String s) => switch (s) {
  'active' => Tw.rose600,
  'recovering' => Tw.amber600,
  _ => Tw.emerald600,
};

/// A part of the page with nothing in it yet.
class _Nothing extends StatelessWidget {
  const _Nothing(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Row(
      children: [
        Icon(icon, size: 22, color: Tw.gray500),
        const SizedBox(width: 14),
        Expanded(child: Text(text, style: tx(14.5, Tw.gray400, height: 1.4))),
      ],
    ),
  );
}

class _Vitals extends StatelessWidget {
  const _Vitals(this.off);

  final Map off;

  @override
  Widget build(BuildContext context) {
    final heart = off['heart_rate'], hrv = off['hrv'] as Map;
    return PairGrid(
      children: [
        StatCard(
          label: 'Resting pulse',
          value: heart is Map ? '${heart['value']}' : '–',
          sub: heart is Map ? capital(heart['status']) : null,
          colour: Tw.rose400,
          info: 'Beats a minute, read by the phone camera. Fitter athletes tend to have a lower one.',
        ),
        StatCard(
          label: 'HRV',
          value: '${hrv['value']}',
          sub: capital(hrv['status']),
          colour: Tw.indigo400,
          info: 'The small differences between heartbeats, in milliseconds. Higher usually means better rested.',
        ),
      ],
    );
  }
}

/// How well the server knows what is normal for this athlete.
class _Baseline extends StatelessWidget {
  const _Baseline(this.insight);

  final Json insight;

  @override
  Widget build(BuildContext context) {
    final on = insight['baseline_active'] == true;
    final days = (insight['baseline_days'] as num?)?.toInt() ?? 0;
    final off = insight['deviations'];
    final trust = insight['confidence'];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Label(
            on ? 'Against their own normal' : 'Learning their normal',
            size: 12,
            icon: Icons.person_search_outlined,
          ),
          const SizedBox(height: 8),
          Text(
            on ? 'From $days days of check-ins.' : 'After 14 days of check-ins they are compared with themselves instead of everybody else.',
            style: tx(14, Tw.gray500, height: 1.5),
          ),
          if (!on) ...[
            const SizedBox(height: 16),
            GrowBar(value: (days / 14).clamp(0, .95), colour: Tw.indigo500),
            const SizedBox(height: 8),
            Text('$days of 14 days', style: tx(13, Tw.gray400)),
          ] else ...[
            const SizedBox(height: 6),
            if (off is Map)
              for (final m in Metric.all)
                if (off[m.key] case final Map d) _deviation(m, d),
            if (trust is Map && trust['enough_data'] == true) ..._trust(trust),
          ],
        ],
      ),
    );
  }

  Widget _deviation(Metric m, Map d) {
    final (icon, word, ink) = switch (d['status']) {
      'below' => (Icons.south_rounded, 'Below normal', Tw.amber400),
      'low' => (Icons.south_east_rounded, 'Slightly low', Tw.amber400),
      'above' => (Icons.north_rounded, 'Above normal', Tw.blue400),
      _ => (Icons.drag_handle_rounded, 'Normal', Tw.emerald400),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          MetricIcon(m),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.label, style: tx(14.5, Tw.ink, weight: semibold)),
                Text(
                  'Usually ${d['mean'] ?? '–'}',
                  style: tx(13, Tw.gray500, height: 1.35),
                ),
              ],
            ),
          ),
          Icon(icon, size: 16, color: ink),
          const SizedBox(width: 5),
          Text(word, style: tx(13, ink, weight: semibold)),
          SizedBox(
            width: 38,
            child: Text(
              '${d['value'] ?? '–'}',
              textAlign: TextAlign.right,
              style: score(24, Tw.ink),
            ),
          ),
        ],
      ),
    );
  }

  Iterable<Widget> _trust(Map trust) sync* {
    final value = (trust['score'] as num?) ?? 0;
    final (fill, ink) = value >= 85
        ? (Tw.emerald500, Tw.emerald400)
        : value >= 70
        ? (Tw.blue500, Tw.blue400)
        : (Tw.amber500, Tw.amber400);
    yield Divider(height: 37, color: Tw.gray700);
    yield Row(
      children: [
        Expanded(
          child: Text(
            'How far to trust it',
            style: tx(14.5, Tw.ink, weight: semibold),
          ),
        ),
        Text(
          ['$value%', if (trust['label'] != null) trust['label']].join('  '),
          style: tx(14, ink, weight: semibold),
        ),
      ],
    );
    yield const SizedBox(height: 10);
    yield GrowBar(value: value / 100, colour: fill);
    if (trust['flags'] case final List flags) {
      for (final f in flags) {
        yield Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 17, color: Tw.amber400),
              const SizedBox(width: 8),
              Expanded(
                child: Text('$f', style: tx(13, Tw.gray400, height: 1.45)),
              ),
            ],
          ),
        );
      }
    }
  }
}

/// A sports academy's sessions, by how hard and how long.
class _Sessions extends StatelessWidget {
  const _Sessions(this.logs);

  final List<Json> logs;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
    child: Column(
      children: [
        for (final (i, l) in logs.take(10).indexed) ...[
          if (i > 0) Divider(height: 1, color: Tw.gray700),
          _one(l),
        ],
      ],
    ),
  );

  Widget _one(Json log) {
    final note = '${log['coach_notes'] ?? ''}'.trim();
    final colour = switch (log['intensity']) {
      'High' => Tw.rose500,
      'Medium' => Tw.amber500,
      _ => Tw.emerald500,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(
              color: colour,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${log['intensity'] ?? 'Unrated'} effort',
                  style: tx(15, Tw.ink, weight: semibold, height: 1.35),
                ),
                Text(
                  [
                    Fmt.fullDate(rowTime(log)),
                    'RPE ${log['rpe'] ?? '–'}',
                    ?effortMeaning(log['rpe'] as num?),
                  ].join('  ·  '),
                  style: tx(13, Tw.gray500, height: 1.45),
                ),
                if (note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(note, style: tx(13.5, Tw.gray400, height: 1.5)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text.rich(
            TextSpan(
              text: '${log['duration'] ?? '–'}',
              children: [
                TextSpan(text: ' min', style: tx(13, Tw.gray500, height: 1)),
              ],
            ),
            style: score(26, Tw.ink),
          ),
        ],
      ),
    );
  }
}

class _Attendance extends StatelessWidget {
  const _Attendance(this.days);

  final List<Json> days;

  @override
  Widget build(BuildContext context) {
    final here = days.where((d) => d['status'] == 'present').length;
    final share = here / days.length;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$here of ${days.length} sessions',
                  style: tx(15, Tw.ink, weight: semibold),
                ),
              ),
              Text(
                '${(share * 100).round()}%',
                style: score(28, Tw.emerald400),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [for (final d in days) _day(d)],
          ),
        ],
      ),
    );
  }

  Widget _day(Json d) {
    final here = d['status'] == 'present';
    return Semantics(
      label: '${Fmt.date(d['date'])}, ${here ? 'present' : 'absent'}',
      excludeSemantics: true,
      child: SizedBox(
        width: 44,
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: here ? Tw.emerald500 : Tw.rose500.withValues(alpha: .16),
                shape: BoxShape.circle,
              ),
              child: Icon(
                here ? Icons.check_rounded : Icons.close_rounded,
                size: 18,
                color: here ? Colors.white : Tw.rose400,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              Fmt.date(d['date']),
              maxLines: 1,
              style: tx(11, Tw.gray500, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}
