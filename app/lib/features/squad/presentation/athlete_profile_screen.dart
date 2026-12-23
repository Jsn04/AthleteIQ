import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/metrics.dart';
import '../../../core/utils/format.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/polling.dart';
import '../../../core/web/trend_chart.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/weekly_report_screen.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../auth/application/auth_providers.dart';
import '../../checkin/presentation/widgets/chips.dart' show DropIn;
import '../../gym/presentation/widgets/gym_log_modal.dart';
import '../../gym/presentation/widgets/gym_parts.dart';
import '../../sessions/presentation/bulk_log_modal.dart';
import '../application/squad_providers.dart';
import 'widgets/athlete_parts.dart';
import 'widgets/injury_modal.dart';

/// Everything the coach knows about one athlete: `/athlete/:name`.
class AthleteProfileScreen extends ConsumerStatefulWidget {
  const AthleteProfileScreen({super.key, required this.name});

  final String name;

  @override
  ConsumerState<AthleteProfileScreen> createState() =>
      _AthleteProfileScreenState();
}

const _ranges = {'7D': 7, '14D': 14, '30D': 30, 'All': 999};

class _AthleteProfileScreenState extends ConsumerState<AthleteProfileScreen>
    with Polling {
  String _range = '7D';
  bool _model = false;
  bool _clearing = false;

  String get _name => widget.name;

  @override
  void poll() {
    refreshAthlete(ref, _name);
    ref
      ..invalidate(trainingLogsProvider(_name))
      ..invalidate(attendanceLogProvider(_name));
  }

  /// Has the server work its answers out again, rather than repeat them.
  Future<void> _refresh() async {
    final me = ref.read(sessionProvider);
    if (me == null || _clearing) return;
    setState(() => _clearing = true);
    await ref
        .read(squadRepositoryProvider)
        .forget(me.academyId, _name)
        .catchError((_) {});
    if (!mounted) return;
    poll();
    await ref.read(historyProvider(_name).future).then((_) {}, onError: (_) {});
    if (mounted) setState(() => _clearing = false);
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
    final injuries = ref.watch(injuriesProvider(_name)).value ?? const [];
    final attendance =
        ref.watch(attendanceLogProvider(_name)).value ?? const [];

    if (!loaded.hasValue) {
      return WebPage(
        about: _name,
        onRefresh: _refresh,
        children: [
          if (loaded.hasError && !loaded.isLoading)
            LoadFailed(onRetry: _refresh)
          else
            const PageSkeleton(),
        ],
      );
    }

    final all = loaded.value!;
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
    final shown = chartRows(history.take(_ranges[_range]!));
    final hrv = (insight?['deviations'] as Map?)?['hrv'];

    return WebPage(
      about: _name,
      onRefresh: _refresh,
      children: [
        _header(gym, history.length, insight, injuries),
        const Gap(32),
        PairGrid(children: _headline(gym, insight, risk, logs, history.length)),
        const Gap(16),
        if (risk?['ml_risk_score'] != null) _experimental(risk!),
        const Gap(16),
        if (hrv is Map) ...[
          _Vitals(insight!['deviations'] as Map),
          const Gap(32),
        ],
        if (insight != null) ...[_Baseline(insight), const Gap(32)],
        _trends(shown),
        const Gap(24),
        _recovery(insight),
        const Gap(24),
        InjuryPrediction(risk, signals: true),
        const Gap(24),
        WebCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Label('Recent Wellness Metrics', size: 12),
              const SizedBox(height: 24),
              if (shown.isEmpty)
                const _Quiet('No data to display.', height: 200)
              else
                TrendChart(
                  rows: shown,
                  height: 240,
                  series: const [
                    Series('Energy', 'energy', Tw.blue500),
                    Series('Sleep', 'sleep', Tw.indigo500),
                    Series('Soreness', 'soreness', Tw.rose500),
                    Series('Mood', 'mood', Tw.amber500),
                  ],
                ),
            ],
          ),
        ),
        const Gap(24),
        _Sessions(logs, gym: gym),
        const Gap(40),
        _Logs(history),
        const Gap(40),
        _Attendance(attendance),
        const Gap(40),
        _injuries(injuries),
      ],
    );
  }

  Widget _header(bool gym, int entries, Json? insight, List<Json> injuries) {
    final active = injuries.where((i) => i['status'] == 'active').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Semantics(
              container: true,
              button: true,
              label: 'Back',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).maybePop(),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Text('←', style: tx(20, Tw.gray400)),
                      const SizedBox(width: 8),
                      Text('BACK', style: tx(14, Tw.gray400, weight: bold)),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RisingTitle(
                    _name,
                    style: tx(30, Colors.white, weight: black, tracking: tight),
                  ),
                  const SizedBox(height: 4),
                  Label(
                    '${gym ? 'Member Training Profile' : 'Athlete Performance Profile'} · $entries Entries',
                    weight: bold,
                    tracking: 0,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (insight != null) RiskBadge('${insight['risk'] ?? ''}'),
            if (active > 0)
              Tag(
                '🩹 $active Active ${active == 1 ? 'Injury' : 'Injuries'}',
                colour: Tw.rose400,
                size: 12,
                weight: black,
                tracking: 0,
                upper: false,
              ),
            WebButton(
              '📊 Weekly Report',
              onTap: () => showWeeklyReport(context, _name),
              fill: Tw.indigo600,
            ),
            WebButton('🩹 Injury Log', onTap: _logInjury, fill: Tw.rose600),
            WebButton(
              gym ? '+ Log Gym Session' : '+ Log Session',
              onTap: () => _logSession(gym),
              fill: Tw.emerald600,
            ),
            WebButton(
              _clearing ? 'Refreshing...' : 'Refresh Data',
              onTap: _refresh,
              busy: _clearing,
              fill: Tw.gray800,
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _headline(
    bool gym,
    Json? insight,
    Json? risk,
    List<Json> logs,
    int entries,
  ) {
    final score = (insight?['metrics'] as Map?)?['readiness'];
    final cards = headlineCards(
      insight == null || score == null ? insight : {...insight, 'score': score},
      risk,
      entries,
    );
    cards[1] = StatCard(
      label: 'Injury Risk',
      value: risk?['injury_risk_score'] == null
          ? '—'
          : '${risk!['injury_risk_score']}/100',
      colour: Tw.riskKey(risk?['risk_level'] as String?) == 'red'
          ? Tw.rose400
          : Tw.amber400,
    );
    if (gym) cards[2] = weekCard(logs, 'this member');
    return cards;
  }

  /// Off by default and grey, so nobody takes it for the score above it.
  Widget _experimental(Json risk) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        container: true,
        button: true,
        expanded: _model,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _model = !_model),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedRotation(
                  turns: _model ? .25 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: Text('›', style: tx(12, Tw.gray500, weight: bold)),
                ),
                const SizedBox(width: 6),
                Text(
                  '${_model ? 'Hide' : 'Show'} experimental ML model',
                  style: tx(12, Tw.gray500, weight: bold),
                ),
              ],
            ),
          ),
        ),
      ),
      if (_model)
        DropIn(
          child: WebCard(
            dashed: true,
            colour: Tw.gray800.withValues(alpha: .5),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Expanded(child: Label('AI Model Risk')),
                    Tag(
                      'Experimental',
                      colour: Tw.gray500,
                      fill: Colors.transparent,
                      border: Tw.gray600,
                      radius: 4,
                      size: 9,
                      tracking: 0,
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${risk['ml_risk_score']}/100',
                  style: tx(30, Tw.gray300, weight: black),
                ),
                const SizedBox(height: 8),
                Text(
                  'Probability of injury within 7 days, from a machine-learning model trained on workload patterns (ACWR, monotony, load spikes, wellness). Trained on simulated data only, not yet validated on real outcomes. Not a substitute for the Injury Risk score above.',
                  style: tx(12, Tw.gray500, height: relaxed),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _trends(List<Json> rows) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'WELLNESS TRENDS',
                style: tx(18, Colors.white, weight: black, tracking: tight),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Tw.gray900,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  for (final r in _ranges.keys)
                    Semantics(
                      selected: r == _range,
                      child: WebButton(
                        r,
                        onTap: () => setState(() => _range = r),
                        size: 10,
                        weight: black,
                        radius: 4,
                        fill: r == _range ? Tw.blue600 : Colors.transparent,
                        colour: r == _range ? Colors.white : Tw.gray500,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 8,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (rows.isEmpty)
          const _Quiet('No wellness data yet for this range.', height: 300)
        else
          TrendChart(
            key: ValueKey(_range),
            rows: [
              for (final r in rows) {...r, 'readiness': _readiness(r)},
            ],
            height: 300,
            legend: false,
            series: [
              const Series(
                'Readiness Score',
                'readiness',
                Tw.blue500,
                width: 3,
                dots: false,
                filled: true,
              ),
              Series(
                'Energy',
                'energy',
                Tw.blue500.withValues(alpha: .38),
                width: 1,
                dots: false,
              ),
            ],
          ),
      ],
    ),
  );

  num? _readiness(Json r) {
    final v = [r['energy'], r['sleep'], r['soreness'], r['mood']];
    if (v.any((x) => x is! num)) return null;
    final [e, s, so, m] = v.cast<num>();
    return double.parse(((e + s + (10 - so) + m) / 4).toStringAsFixed(1));
  }

  Widget _recovery(Json? insight) {
    final text = said(insight?['insight']) ?? said(insight?['athlete_message']);
    return WebCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Label('🤖 Recovery Insight', colour: Tw.blue400, tracking: 0),
          const SizedBox(height: 12),
          Text(
            text == null ? 'Gathering wellness patterns...' : '"$text"',
            style: tx(
              14,
              text == null ? Tw.gray500 : Tw.gray200,
              italic: true,
              height: relaxed,
            ),
          ),
        ],
      ),
    );
  }

  Widget _injuries(List<Json> injuries) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Label('🩹 Injury History', size: 12)),
            WebButton(
              '+ Log Injury',
              onTap: _logInjury,
              fill: Tw.rose600,
              weight: black,
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (injuries.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: _Quiet('No injuries logged yet.', italic: false),
          ),
        for (final i in injuries)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: WebCard.inset(
              colour: Tw.gray900,
              border: Tw.gray700,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${i['body_part']} — ${i['injury_type']}',
                    style: tx(14, Colors.white, weight: black),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${i['date_occurred'] ?? ''}',
                    style: tx(12, Tw.gray500),
                  ),
                  if ('${i['notes'] ?? ''}'.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '"${i['notes']}"',
                        style: tx(12, Tw.gray400, italic: true),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Tag(
                        '${i['severity'] ?? ''}',
                        colour: severityColour(i['severity']),
                        size: 12,
                        weight: black,
                        tracking: 0,
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 140,
                        child: WebSelect(
                          value: '${i['status'] ?? 'active'}',
                          name: 'Injury status',
                          options: const ['active', 'recovering', 'cleared'],
                          label: capital,
                          fill: Tw.gray800,
                          border: Tw.gray700,
                          onChanged: (s) => _setStatus(i, s),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text, {this.height = 48, this.italic = true});

  final String text;
  final double height;
  final bool italic;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: tx(14, Tw.gray500, italic: italic),
      ),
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
          label: 'Heart Rate',
          value: heart is Map ? '${heart['value']}' : '—',
          sub: heart is Map ? heart['status'] as String? : null,
          colour: Tw.rose400,
          info: 'Resting heart rate measured via phone camera PPG. Lower resting HR generally indicates better cardiovascular fitness.',
        ),
        StatCard(
          label: 'HRV',
          value: '${hrv['value']}',
          sub: hrv['status'] as String?,
          colour: Tw.indigo400,
          info: 'Heart Rate Variability (RMSSD). It measures beat-to-beat variation. Higher HRV means better recovery and readiness to train.',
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
    return WebCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'BASELINE INTELLIGENCE',
                style: tx(14, Colors.white, weight: black, tracking: tight),
              ),
              const SizedBox(width: 12),
              Tag(
                on ? 'Active' : 'Building',
                colour: on ? Tw.emerald400 : Tw.gray400,
                fill: on ? null : Tw.gray700.withValues(alpha: .5),
                border: on ? null : Tw.gray600,
                radius: 8,
                tracking: 0,
                upper: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (on) ..._ready(days) else ..._building(days),
        ],
      ),
    );
  }

  List<Widget> _building(int days) => [
    Text(
      'Personal baseline requires 14 days of check-in data',
      style: tx(14, Tw.gray400),
    ),
    const SizedBox(height: 12),
    Row(
      children: [
        Expanded(
          child: GrowBar(
            value: (days / 14).clamp(0, .95),
            colour: Tw.indigo500,
            track: Tw.gray700,
            height: 8,
          ),
        ),
        const SizedBox(width: 12),
        Text('$days/14 days', style: tx(12, Tw.gray400, weight: bold)),
      ],
    ),
    const SizedBox(height: 8),
    Text(
      'Using generic thresholds until baseline is ready. Scores will become more personalized after ${(14 - days).clamp(0, 14)} more days.',
      style: tx(10, Tw.gray500),
    ),
  ];

  List<Widget> _ready(int days) {
    final off = insight['deviations'];
    final trust = insight['confidence'];
    return [
      Text(
        'Personal baseline built from $days days of data',
        style: tx(12, Tw.gray400),
      ),
      const SizedBox(height: 16),
      if (off is Map)
        PairGrid(
          gap: 12,
          children: [
            for (final (label, key, fill, _) in answers)
              if (off[key] case final Map d) _deviation(label, d, fill),
          ],
        ),
      if (trust is Map && trust['enough_data'] == true) ...[
        const SizedBox(height: 20),
        _trust(trust, days),
      ],
    ];
  }

  Widget _deviation(String label, Map d, Color fill) {
    final (icon, word, ink) = switch (d['status']) {
      'below' => ('↓', 'below normal', Tw.amber400),
      'low' => ('↘', 'slightly low', Tw.amber400),
      'normal' => ('↔', 'normal', Tw.emerald400),
      'above' => ('↑', 'above normal', Tw.blue400),
      _ => ('↔', 'above normal', Tw.emerald400),
    };
    return WebCard.inset(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Label(label, weight: bold, tracking: 0)),
              Text('${d['value']}/10', style: tx(12, ink, weight: black)),
            ],
          ),
          const SizedBox(height: 6),
          GrowBar(value: ((d['value'] as num?) ?? 0) / 10, colour: fill),
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('$icon $word', style: tx(10, ink, weight: bold)),
              Text('(avg ${d['mean'] ?? '—'})', style: tx(9, Tw.gray500)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _trust(Map trust, int days) {
    final score = (trust['score'] as num?) ?? 0;
    final (fill, ink) = score >= 85
        ? (Tw.emerald500, Tw.emerald400)
        : score >= 70
        ? (Tw.blue500, Tw.blue400)
        : (Tw.amber500, Tw.amber400);
    final flags = trust['flags'];
    return WebCard.inset(
      colour: fill.withValues(alpha: .05),
      border: fill.withValues(alpha: .2),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Data Trust',
                  style: tx(12, Tw.gray300, weight: black),
                ),
              ),
              Text(
                [
                  '$score%',
                  if (trust['label'] != null) trust['label'],
                ].join(' · '),
                style: tx(14, ink, weight: black),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GrowBar(value: score / 100, colour: fill),
          const SizedBox(height: 8),
          Text(
            'Check-in consistency: $days/14 days',
            style: tx(10, Tw.gray500),
          ),
          if (flags is List)
            for (final f in flags)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('⚠ $f', style: tx(10, Tw.amber400)),
              ),
        ],
      ),
    );
  }
}

class _Sessions extends StatelessWidget {
  const _Sessions(this.logs, {required this.gym});

  final List<Json> logs;
  final bool gym;

  @override
  Widget build(BuildContext context) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          gym ? 'RECENT GYM SESSIONS' : 'RECENT TRAINING SESSIONS',
          style: tx(14, Colors.white, weight: black, tracking: tight),
        ),
        const SizedBox(height: 8),
        if (logs.isEmpty) const _Quiet('No logs on record.', height: 96),
        for (final log in logs.take(10))
          Padding(padding: const EdgeInsets.only(top: 16), child: _one(log)),
      ],
    ),
  );

  Widget _one(Json log) {
    final note = '${(gym ? log['notes'] : log['coach_notes']) ?? ''}'.trim();
    final minutes = gym ? log['session_duration'] : log['duration'];
    return WebCard.inset(
      border: Tw.gray700,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Label(
                  '${log['intensity'] ?? '—'} Intensity',
                  colour: Tw.blue400,
                  tracking: 0,
                ),
              ),
              Label(Fmt.fullDate(rowTime(log)), weight: bold, tracking: 0),
            ],
          ),
          const SizedBox(height: 8),
          if (gym) ...[
            Text(
              '${log['workout_type'] ?? 'Session'}',
              style: tx(14, Colors.white, weight: black),
            ),
            const SizedBox(height: 4),
            Text(
              [
                minutes == null ? '—' : '$minutes mins',
                if (log['progression'] != null) '${log['progression']} weight',
              ].join(' · '),
              style: tx(12, Tw.gray400, weight: bold),
            ),
            if (parts(log).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: BodyParts(log),
              ),
            if (log['goal_progress'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Label(
                  '${log['goal_progress']}',
                  colour: goalColour(log['goal_progress']),
                ),
              ),
          ] else ...[
            Text(
              'RPE: ${log['rpe'] ?? '—'}/10',
              style: tx(12, Tw.gray400, weight: bold),
            ),
            const SizedBox(height: 4),
            Text(
              '${minutes ?? '—'} mins',
              style: tx(14, Colors.white, weight: black),
            ),
          ],
          if (note.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, color: Tw.gray700),
            ),
            Text(
              '"$note"',
              style: tx(11, Tw.gray500, italic: true, height: relaxed),
            ),
          ],
        ],
      ),
    );
  }
}

class _Logs extends StatelessWidget {
  const _Logs(this.rows);

  final List<Json> rows;

  @override
  Widget build(BuildContext context) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Label('All Wellness Logs', size: 12),
        const SizedBox(height: 16),
        if (rows.isEmpty) const _Quiet('No check-ins recorded yet.'),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 48,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Label(
                      Fmt.date(rowTime(row)),
                      weight: bold,
                      tracking: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: WebCard.inset(
                    colour: Tw.gray900,
                    border: Tw.gray700,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            for (final (label, key, _, ink) in answers)
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      '${row[key] ?? '—'}',
                                      style: tx(16, ink, weight: black),
                                    ),
                                    Label(
                                      label,
                                      size: 8,
                                      weight: bold,
                                      tracking: 0,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        if ('${row['notes'] ?? ''}'.trim().isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Divider(height: 1, color: Tw.gray800),
                          ),
                          Text(
                            '"${row['notes']}"',
                            style: tx(12, Tw.gray400, italic: true),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _Attendance extends StatelessWidget {
  const _Attendance(this.days);

  final List<Json> days;

  @override
  Widget build(BuildContext context) {
    final here = days.where((d) => d['status'] == 'present').length;
    return WebCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Label('📅 Attendance (Last 30 Days)', size: 12),
          if (days.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${(here / days.length * 100).round()}% attendance rate',
                style: tx(12, Tw.emerald400, weight: black),
              ),
            ),
          const SizedBox(height: 16),
          if (days.isEmpty)
            const _Quiet('No attendance logged yet.', italic: false),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final d in days) _day(d)],
          ),
        ],
      ),
    );
  }

  Widget _day(Json d) {
    final here = d['status'] == 'present';
    final fill = here ? Tw.emerald500 : Tw.rose500;
    return Semantics(
      label: '${Fmt.date(d['date'])}, ${here ? 'present' : 'absent'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: fill.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fill.withValues(alpha: .2)),
        ),
        child: Column(
          children: [
            Text(
              here ? '✓' : '✗',
              style: tx(12, here ? Tw.emerald400 : Tw.rose400, weight: black),
            ),
            Text(Fmt.date(d['date']), style: tx(9, Tw.gray500)),
          ],
        ),
      ),
    );
  }
}
