import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../auth/application/auth_providers.dart';
import '../../gym/data/gym_options.dart';
import '../../squad/application/squad_providers.dart';
import 'plan_output.dart';

/// How many of the squad should rest, ease off or push today, by the
/// website's own cut-offs. Athletes whose score is not known are left out of
/// the average; the site counts a failed answer as nought.
class SquadReadiness {
  SquadReadiness(this.total, Iterable<Json?> insights) {
    var sum = 0;
    for (final i in insights) {
      if (i == null) continue;
      final score = (i['score'] as num?)?.round() ?? 50;
      final risk = Tw.riskKey(i['risk'] as String?);
      known++;
      sum += score;
      if (score < 45 || risk == 'red') {
        rest++;
      } else if (score < 62 || risk == 'yellow') {
        modified++;
      } else if (score >= 85) {
        push++;
      }
    }
    average = known == 0 ? 0 : (sum / known).round();
  }

  final int total;
  int known = 0, average = 0, rest = 0, modified = 0, push = 0;

  List<Widget> get tags => [
    if (rest > 0) SquadTag('🔴 $rest rest', Tw.red400),
    if (modified > 0) SquadTag('🟡 $modified modified', Tw.yellow400),
    if (push > 0) SquadTag('🟢 $push push', Tw.green400),
  ];
}

/// An AI session for the squad, or for one gym member: `/session-planner`.
class SessionPlannerScreen extends ConsumerStatefulWidget {
  const SessionPlannerScreen({super.key});

  @override
  ConsumerState<SessionPlannerScreen> createState() =>
      _SessionPlannerScreenState();
}

class _SessionPlannerScreenState extends ConsumerState<SessionPlannerScreen> {
  static const _none = '';

  final _area = TextEditingController();
  final _muscles = <String>{};
  String? _focus;
  int _minutes = 60;
  String _match = 'no_match';
  String _member = _none;
  final _extras = <String>[];

  bool _busy = false;
  String? _error;
  Json? _plan;

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final me = ref.read(sessionProvider);
    if (me == null || _focus == null || !requireAccess(ref)) return;
    if (me.isGym && _member == _none) {
      setState(() => _error = 'Select a member to plan for.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final area = me.isGym ? _muscles.join(', ') : _area.text.trim();
    try {
      final r = await ref.read(squadRepositoryProvider).plan(me.academyId, {
        'focus': _focus,
        'duration': _minutes,
        'specific_area': area.isEmpty ? null : area,
        'match_proximity': me.isGym ? 'no_match' : _match,
        if (me.isGym) ...{
          'academy_type': 'gym',
          'member_names': [
            _member,
            for (final e in _extras)
              if (e != _none) e,
          ],
        },
      });
      final plan = r['plan'];
      if (r['status'] == 'trial_expired') {
        _error = 'Your 14-day free trial has expired. Contact us to upgrade.';
      } else if (plan is Json) {
        _plan = plan;
      } else {
        _error =
            said(r['message']) ?? 'Something went wrong. Please try again.';
      }
    } on ApiException {
      _error = 'Failed to generate session plan. Please try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final gym = me.isGym;
    final roster = ref.watch(rosterProvider);
    final squad = ref.watch(squadProvider);
    if (!roster.hasValue) {
      return WebPage(
        padding: 24,
        children: [
          if (roster.hasError)
            LoadFailed(onRetry: () async => ref.invalidate(rosterProvider))
          else
            const PageSkeleton(),
        ],
      );
    }
    final insights = [
      if (!gym)
        for (final a in squad) ref.watch(insightProvider('${a['name']}')),
    ];
    final ready = SquadReadiness(squad.length, insights.map((i) => i.value));
    final waiting = insights.any((i) => i.isLoading && !i.hasValue);

    return WebPage(
      padding: 24,
      children: [
        _header(gym, me.coachSport, squad.length),
        const Gap(32),
        if (gym)
          _who([for (final m in squad) '${m['name']}'])
        else
          _banner(ready, waiting),
        const Gap(24),
        if (_plan case final plan?)
          PlanOutput(
            plan,
            squad: gym ? null : ready,
            onReset: () => setState(() {
              _plan = null;
              _error = null;
            }),
          )
        else
          _form(gym),
      ],
    );
  }

  Widget _header(bool gym, String sport, int count) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          RisingTitle(
            'Session Planner',
            style: tx(30, Colors.white, weight: black, tracking: tight),
          ),
          if (sport.isNotEmpty)
            Tag(
              '$sport only',
              colour: Tw.blue400,
              size: 12,
              weight: black,
              tracking: wider,
            ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        gym
            ? 'AI-generated 1-to-1 workout plans · $count members'
            : 'AI-generated session plans · $count athletes',
        style: tx(14, Tw.gray400),
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (gym)
            QuietButton(
              '📒 Training Log',
              onTap: () => context.push(AppRoutes.trainingLog),
            ),
          QuietButton('← Dashboard', onTap: () => goHome(context)),
        ],
      ),
    ],
  );

  Widget _banner(SquadReadiness ready, bool waiting) => WebCard(
    padding: const EdgeInsets.all(16),
    child: Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text.rich(
          TextSpan(
            text: 'Squad avg readiness today:  ',
            children: [
              TextSpan(
                text: ready.known == 0
                    ? (waiting ? '...' : '—')
                    : '${ready.average}/100',
                style: tx(
                  18,
                  ready.known == 0
                      ? Tw.gray500
                      : ready.average >= 70
                      ? Tw.green400
                      : ready.average >= 50
                      ? Tw.yellow400
                      : Tw.red400,
                  weight: black,
                ),
              ),
            ],
          ),
          style: tx(14, Tw.gray400),
        ),
        ...ready.tags,
        if (ready.tags.isEmpty && ready.known > 0 && !waiting)
          const SquadTag('✅ Full squad cleared', Tw.green400),
      ],
    ),
  );

  Widget _who(List<String> names) {
    Widget pick(
      String value,
      String empty,
      Iterable<String> from,
      ValueChanged<String> on,
    ) => WebSelect(
      value: value,
      name: 'Member',
      options: [_none, ...from],
      label: (n) => n == _none ? empty : n,
      onChanged: (n) => setState(() => on(n)),
    );
    return WebCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Who are you training?', size: 12, must: true),
          pick(_member, '— Select a member —', names, (n) {
            _member = n;
            _extras.remove(n);
            _error = null;
          }),
          if (_member != _none) ...[
            const SizedBox(height: 12),
            for (var i = 0; i < _extras.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: pick(
                        _extras[i],
                        '— Select member —',
                        names.where(
                          (n) =>
                              n != _member &&
                              (n == _extras[i] || !_extras.contains(n)),
                        ),
                        (n) => _extras[i] = n,
                      ),
                    ),
                    CloseX(onTap: () => setState(() => _extras.removeAt(i))),
                  ],
                ),
              ),
            if (_extras.length < 3)
              WebButton(
                '+ Add another member',
                onTap: () => setState(() => _extras.add(_none)),
                colour: Tw.purple400,
                border: Tw.purple500.withValues(alpha: .3),
                radius: 8,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _title(
    String text, {
    double size = 14,
    bool must = false,
    bool optional = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text.rich(
      TextSpan(
        text: text.toUpperCase(),
        children: [
          if (must)
            TextSpan(
              text: ' *',
              style: tx(size, Tw.red400, weight: black),
            ),
          if (optional)
            TextSpan(text: ' (optional)', style: tx(size, Tw.gray500)),
        ],
      ),
      semanticsLabel: text,
      style: tx(
        size,
        size < 14 ? Tw.gray400 : Tw.gray300,
        weight: black,
        tracking: widest,
      ),
    ),
  );

  Widget _chips(Iterable<(String, bool, VoidCallback)> all) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (label, on, tap) in all)
        Pill(label, on: on, solid: true, onTap: () => setState(tap)),
    ],
  );

  Widget _form(bool gym) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title('Session Focus', must: true),
        _chips([
          for (final f
              in gym
                  ? const [
                      'Strength',
                      'Hypertrophy',
                      'Cardio',
                      'HIIT',
                      'Flexibility',
                      'Recovery',
                    ]
                  : const [
                      'Fitness',
                      'Skill',
                      'Tactical',
                      'Match Prep',
                      'Recovery',
                    ])
            (f, f == _focus, () => _focus = f),
        ]),
        const SizedBox(height: 28),
        _title('Duration'),
        _chips([
          for (final d in const [45, 60, 75, 90])
            ('$d min', d == _minutes, () => _minutes = d),
        ]),
        const SizedBox(height: 28),
        if (gym) ...[
          _title('Target Muscle Groups', optional: true),
          _chips([
            for (final m in GymOptions.muscles)
              (
                m,
                _muscles.contains(m),
                () =>
                    _muscles.contains(m) ? _muscles.remove(m) : _muscles.add(m),
              ),
          ]),
        ] else ...[
          _title('Anything specific to work on?', optional: true),
          WebInput(
            controller: _area,
            hint: 'e.g. backhand clears, set pieces, net play, finishing...',
            focus: Tw.purple500,
            capitals: TextCapitalization.sentences,
          ),
          const SizedBox(height: 28),
          _title('Match coming up?'),
          _chips([
            for (final (label, value) in const [
              ('No match', 'no_match'),
              ('Match in 3+ days', 'match_3plus'),
              ('Match tomorrow', 'match_tomorrow'),
              ('Match today', 'match_today'),
            ])
              (label, value == _match, () => _match = value),
          ]),
        ],
        const SizedBox(height: 28),
        if (_error != null) ...[WebError(_error!), const SizedBox(height: 28)],
        WebButton(
          _busy ? '⏳ Building your session plan...' : '✨ Generate Session Plan',
          onTap: _focus == null ? null : _generate,
          busy: _busy,
          fill: Tw.purple600,
          size: 16,
          weight: black,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        if (_focus == null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Select a session focus to continue',
              textAlign: TextAlign.center,
              style: tx(12, Tw.gray500),
            ),
          ),
      ],
    ),
  );
}
