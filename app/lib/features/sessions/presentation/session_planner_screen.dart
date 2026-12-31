import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/ui/nav.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/ui/stage.dart';
import '../../../core/utils/whatsapp.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../auth/application/auth_providers.dart';
import '../../gym/data/gym_options.dart';
import '../../squad/application/squad_providers.dart';
import 'plan_output.dart';

/// How many of the squad should rest, ease off or push today, by the
/// same cut-offs as the website. Athletes whose score is not known are left
/// out of the average.
class SquadReadiness {
  SquadReadiness(this.total, Iterable<Json?> insights) {
    var sum = 0;
    for (final i in insights) {
      // Nothing recent to go on is not a 50.
      final score = (i?['score'] as num?)?.round();
      if (i == null || score == null) continue;
      final risk = Tw.riskKey(i['risk'] as String?);
      known++;
      sum += score;
      if (score < 45 || risk == 'red') {
        rest++;
      } else if (score < 60 || risk == 'yellow') {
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
    if (rest > 0) Tag('$rest rest', colour: Tw.rose400, dot: true),
    if (modified > 0)
      Tag('$modified go easier', colour: Tw.amber400, dot: true),
    if (push > 0) Tag('$push can push', colour: Tw.emerald400, dot: true),
  ];
}

/// An AI session for the squad, or for one gym member.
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

  /// A session from our own speed skating drills, for a squad with skaters.
  bool _speed = false;
  final _parts = <String>{'stride'};
  String _level = 'beginner';

  bool get _ready => _speed ? _parts.isNotEmpty : _focus != null;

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
    if (me == null || !_ready || !requireAccess(ref)) return;
    if (me.isGym && _member == _none) {
      setState(() => _error = 'Pick a member to plan for.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final area = me.isGym ? _muscles.join(', ') : _area.text.trim();
    try {
      final r = await ref.read(squadRepositoryProvider).plan(me.academyId, {
        if (_speed)
          'speed_skating': {'parts': _parts.toList(), 'level': _level}
        else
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
        _error = 'Your trial has ended. Pick a plan under Academy to carry on.';
      } else if (plan is Json) {
        _plan = plan;
      } else {
        _error =
            said(r['message']) ?? "The plan didn't come through. Try again.";
      }
    } on ApiException {
      _error =
          "The plan didn't come through. Check your connection and try again.";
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
    final insights = [
      if (!gym)
        for (final a in squad) ref.watch(insightProvider('${a['name']}')),
    ];
    final ready = SquadReadiness(squad.length, insights.map((i) => i.value));
    final waiting = insights.any((i) => i.isLoading && !i.hasValue);
    final plan = _plan;

    void restart() => setState(() {
      _plan = null;
      _error = null;
    });

    return PopScope(
      canPop: plan == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) restart();
      },
      child: AppPage(
        // A finished plan opens at its top.
        key: ValueKey(plan == null),
        title: plan == null ? 'Plan a session' : 'Your plan',
        sub: gym
            ? 'Built for one person'
            : 'Built around how the squad is today',
        pacer: plan != null,
        bottom: !roster.hasValue
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: plan == null
                      ? AppButton(
                          _busy
                              ? 'Building your plan'
                              : !_ready
                              ? (_speed
                                    ? 'Pick what to work on'
                                    : 'Pick a focus first')
                              : 'Build the plan',
                          icon: Icons.auto_awesome_rounded,
                          onTap: _ready ? _generate : null,
                          busy: _busy,
                          fill: Tw.indigo600,
                          wide: true,
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: AppButton(
                                'New plan',
                                onTap: restart,
                                fill: Tw.gray850,
                                wide: true,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppButton(
                                'WhatsApp',
                                icon: Icons.send_rounded,
                                onTap: () => openWhatsApp(planMessage(plan)),
                                fill: Tw.green600,
                                wide: true,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
        children: [
          if (!roster.hasValue)
            roster.hasError
                ? LoadFailed(onRetry: () => ref.invalidate(rosterProvider))
                : const PageSkeleton()
          else if (plan != null)
            ...planParts(plan, squad: gym ? null : ready)
          else ...[
            if (gym)
              _who([for (final m in squad) '${m['name']}'])
            else
              _banner(ready, waiting),
            const Gap(26),
            ..._form(
              gym,
              skaters:
                  !gym &&
                  squad.any((a) => '${a['sport']}'.toLowerCase() == 'skating'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _banner(SquadReadiness ready, bool waiting) {
    final level = readyLevel(ready.known == 0 ? null : ready.average);
    return Stage(
      light: Stage.risk(level),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Dial(
            key: ValueKey(waiting),
            value: ready.known == 0 ? null : ready.average,
            colour: Stage.risk(level),
            size: 92,
            stroke: 8,
            track: Stage.track,
            child: Figure(
              ready.known == 0 ? '–' : ready.average,
              style: score(36, Colors.white),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ready to train',
                  style: tx(17, Colors.white, weight: bold),
                ),
                Text('Squad average', style: tx(13, Stage.muted)),
                const SizedBox(height: 8),
                if (waiting && ready.known == 0)
                  Text('Reading the squad', style: tx(14, Stage.muted))
                else if (ready.known == 0)
                  Text(
                    'No check-ins to go on yet',
                    style: tx(14, Stage.muted, height: 1.4),
                  )
                else if (ready.tags.isEmpty)
                  Text(
                    'Everybody is cleared to train',
                    style: tx(14, Stage.muted, height: 1.4),
                  )
                else
                  Wrap(spacing: 6, runSpacing: 6, children: ready.tags),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _who(List<String> names) {
    Widget pick(
      String value,
      String empty,
      Iterable<String> from,
      ValueChanged<String> on,
    ) => AppSelect(
      value: value,
      name: 'Member',
      options: [_none, ...from],
      label: (n) => n == _none ? empty : n,
      onChanged: (n) => setState(() => on(n)),
    );
    return Named(
      'Who is training?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          pick(_member, 'Pick a member', names, (n) {
            _member = n;
            _extras.remove(n);
            _error = null;
          }),
          if (_member != _none) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < _extras.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: pick(
                        _extras[i],
                        'Pick a member',
                        names.where(
                          (n) =>
                              n != _member &&
                              (n == _extras[i] || !_extras.contains(n)),
                        ),
                        (n) => _extras[i] = n,
                      ),
                    ),
                    const SizedBox(width: 8),
                    CloseX(onTap: () => setState(() => _extras.removeAt(i))),
                  ],
                ),
              ),
            if (_extras.length < 3)
              AppButton(
                'Add another member',
                icon: Icons.add_rounded,
                onTap: () => setState(() => _extras.add(_none)),
                colour: Tw.indigo400,
              ),
          ],
        ],
      ),
    );
  }

  Widget _single(
    String title,
    List<String> options,
    int picked,
    ValueChanged<int> onPick,
  ) => Named(
    title,
    child: GlidePills(
      options: options,
      picked: picked,
      onPick: (i) => setState(() => onPick(i)),
    ),
  );

  static const _lengths = [45, 60, 75, 90];
  static const _matches = {
    'no_match': 'No match',
    'match_3plus': 'In 3 days or more',
    'match_tomorrow': 'Tomorrow',
    'match_today': 'Today',
  };

  static const _skatingParts = {
    'stride': 'Straights',
    'corner': 'Corners',
    'start': 'Starts',
  };
  static const _levels = ['beginner', 'intermediate', 'advanced'];

  List<Widget> _speedForm() => [
    AppButton(
      'See all drills in 3D',
      icon: Icons.view_in_ar_rounded,
      onTap: () => openLesson(),
      colour: Tw.indigo400,
    ),
    const Gap(24),
    Named(
      'What to work on',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(:key, :value) in _skatingParts.entries)
            Choice(
              value,
              on: _parts.contains(key),
              onTap: () => setState(
                () =>
                    _parts.contains(key) ? _parts.remove(key) : _parts.add(key),
              ),
            ),
        ],
      ),
    ),
    const Gap(24),
    _single(
      'Level',
      const ['Beginner', 'Intermediate', 'Advanced'],
      _levels.indexOf(_level),
      (i) => _level = _levels[i],
    ),
  ];

  List<Widget> _form(bool gym, {bool skaters = false}) {
    final focuses = gym
        ? const [
            'Strength',
            'Hypertrophy',
            'Cardio',
            'HIIT',
            'Flexibility',
            'Recovery',
          ]
        : const ['Fitness', 'Skill', 'Tactical', 'Match Prep', 'Recovery'];
    return [
      if (skaters) ...[
        _single(
          'Kind of session',
          const ['General', 'Speed skating drills'],
          _speed ? 1 : 0,
          (i) => _speed = i == 1,
        ),
        const Gap(24),
      ],
      if (_speed)
        ..._speedForm()
      else
        _single(
          'Focus',
          focuses,
          _focus == null ? -1 : focuses.indexOf(_focus!),
          (i) => _focus = focuses[i],
        ),
      const Gap(24),
      _single(
        'How long',
        [for (final d in _lengths) '$d min'],
        _lengths.indexOf(_minutes),
        (i) => _minutes = _lengths[i],
      ),
      const Gap(24),
      if (gym)
        Named(
          'Muscle groups',
          optional: true,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in GymOptions.muscles)
                Choice(
                  m,
                  on: _muscles.contains(m),
                  onTap: () => setState(
                    () => _muscles.contains(m)
                        ? _muscles.remove(m)
                        : _muscles.add(m),
                  ),
                ),
            ],
          ),
        )
      else ...[
        _single(
          _speed ? 'Is there a race coming?' : 'Is there a match coming?',
          [
            for (final m in _matches.values)
              _speed && m == 'No match' ? 'No race' : m,
          ],
          _matches.keys.toList().indexOf(_match),
          (i) => _match = _matches.keys.elementAt(i),
        ),
        if (!_speed) const Gap(24),
        if (!_speed)
          Named(
            'Anything to work on',
            optional: true,
            child: AppInput(
              controller: _area,
              hint: 'Net play, set pieces, finishing',
              capitals: TextCapitalization.sentences,
            ),
          ),
      ],
      if (_error != null) ...[const Gap(20), FormError(_error!)],
    ];
  }
}
