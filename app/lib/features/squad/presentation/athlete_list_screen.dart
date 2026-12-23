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
import '../application/squad_providers.dart';

const sports = [
  'Skating',
  'Athletics',
  'Swimming',
  'Badminton',
  'Cricket',
  'Football',
  'Basketball',
  'Wrestling',
  'Kabaddi',
  'Tennis',
  'Volleyball',
  'Boxing',
  'Cycling',
  'Gymnastics',
  'Other',
];

const gymGoals = [
  'Weight Loss',
  'Muscle Gain',
  'Endurance',
  'General Fitness',
  'Athletic Performance',
  'Rehab',
];

String sportIcon(String sport) => switch (sport) {
  'Skating' => '⛸️',
  'Athletics' || 'Endurance' => '🏃',
  'Swimming' => '🏊',
  'Badminton' => '🏸',
  'Cricket' => '🏏',
  'Football' => '⚽',
  'Basketball' => '🏀',
  'Wrestling' => '🤼',
  'Kabaddi' || 'Gymnastics' => '🤸',
  'Tennis' => '🎾',
  'Volleyball' => '🏐',
  'Boxing' => '🥊',
  'Cycling' => '🚴',
  'Other' => '🏅',
  'Weight Loss' => '🔥',
  'Muscle Gain' => '💪',
  'General Fitness' => '⚡',
  'Rehab' => '🩹',
  _ => '🏋️',
};

/// Adding, finding and removing people: `/athletes` on the website.
class AthleteListScreen extends ConsumerStatefulWidget {
  const AthleteListScreen({super.key});

  @override
  ConsumerState<AthleteListScreen> createState() => _AthleteListScreenState();
}

class _AthleteListScreenState extends ConsumerState<AthleteListScreen> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _search = TextEditingController();
  String _sport = sports.first;
  String _only = 'All';
  final _goals = <String>{};
  final _removing = <Object?>{};
  bool _adding = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _search]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(rosterProvider);
    refreshVerdicts(ref);
    await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
  }

  Future<void> _add() async {
    final me = ref.read(sessionProvider);
    final name = _name.text.trim();
    if (me == null || name.isEmpty || (me.isGym && _goals.isEmpty)) return;
    if (!requireAccess(ref)) return;
    setState(() {
      _adding = true;
      _error = null;
    });
    try {
      await ref
          .read(squadRepositoryProvider)
          .add(
            me.academyId,
            name: name,
            sport: me.isGym
                ? _goals.join(', ')
                : (me.coachSport.isEmpty ? _sport : me.coachSport),
            age: int.tryParse(_age.text.trim()),
          );
      _name.clear();
      _age.clear();
      _goals.clear();
      ref.invalidate(rosterProvider);
      await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _adding = false);
  }

  Future<void> _remove(Json athlete) async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    final name = '${athlete['name'] ?? ''}';
    final sure = await showWebModal<bool>(
      context,
      colour: Tw.gray900,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Remove ${me.memberWord}?',
            style: tx(18, Colors.white, weight: black),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              text: 'This will permanently remove ',
              children: [
                TextSpan(
                  text: name,
                  style: tx(14, Colors.white, weight: bold),
                ),
                const TextSpan(text: ' and all their wellness data.'),
              ],
            ),
            style: tx(14, Tw.gray400),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: WebButton(
                  'Cancel',
                  onTap: () => Navigator.of(context).pop(false),
                  border: Tw.gray600,
                  colour: Tw.gray400,
                  size: 14,
                  wide: true,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: WebButton(
                  'Remove',
                  onTap: () => Navigator.of(context).pop(true),
                  fill: Tw.red600,
                  size: 14,
                  weight: black,
                  wide: true,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _removing.add(athlete['id']));
    try {
      await ref
          .read(squadRepositoryProvider)
          .remove(me.academyId, athlete['id'] as Object);
      ref.invalidate(rosterProvider);
      await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
    } on ApiException catch (e) {
      if (mounted) await say(context, "Couldn't remove $name. ${e.message}");
    }
    if (mounted) setState(() => _removing.remove(athlete['id']));
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final roster = ref.watch(rosterProvider);
    final squad = ref.watch(squadProvider);
    final checkins = ref.watch(checkinsProvider);
    final active = squad
        .where((a) => checkins.containsKey(norm(a['name'])))
        .length;
    final word = _search.text.trim().toLowerCase();
    final found = [
      for (final a in squad)
        if ('${a['name']}'.toLowerCase().contains(word) &&
            (_only == 'All' || a['sport'] == _only))
          a,
    ];

    return WebPage(
      padding: 24,
      lazy: true,
      onRefresh: _refresh,
      children: [
        Row(
          key: const ValueKey('header'),
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RisingTitle(
                    'Manage ${me.isGym ? 'Members' : 'Athletes'}',
                    style: tx(30, Colors.white, weight: black, tracking: tight),
                  ),
                  if (me.coachSport.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Tag(
                        '${me.coachSport} only',
                        colour: Tw.blue400,
                        size: 12,
                        weight: black,
                        tracking: wider,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${squad.length} total · $active checked in today',
                    style: tx(14, Tw.gray400),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            QuietButton('← Dashboard', onTap: () => goHome(context)),
          ],
        ),
        const Gap(32),
        if (squad.isNotEmpty) ...[
          _Counts(me.coachSport, squad, key: const ValueKey('counts')),
          const Gap(24),
        ],
        KeyedSubtree(
          key: const ValueKey('form'),
          child: _form(me.isGym, me.coachSport),
        ),
        const Gap(24),
        if (squad.isNotEmpty) ...[
          Row(
            key: const ValueKey('search'),
            children: [
              Expanded(
                child: WebInput(
                  controller: _search,
                  hint: 'Search ${me.membersWord}...',
                  fill: Tw.gray800,
                  focus: Tw.blue500,
                ),
              ),
              if (me.coachSport.isEmpty) ...[
                const SizedBox(width: 12),
                SizedBox(
                  width: 128,
                  child: WebSelect(
                    value: _only,
                    name: 'Filter',
                    fill: Tw.gray800,
                    border: Tw.gray700,
                    options: {
                      'All',
                      for (final a in squad)
                        if ('${a['sport'] ?? ''}'.isNotEmpty) '${a['sport']}',
                    }.toList(),
                    label: (s) => s,
                    onChanged: (s) => setState(() => _only = s),
                  ),
                ),
              ],
            ],
          ),
          const Gap(16),
        ],
        _Panel(
          top: true,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 14, 10),
            child: Row(
              children: [
                Label(
                  me.isGym ? 'Members' : 'Athletes',
                  size: 14,
                  weight: bold,
                  colour: Tw.gray400,
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Tw.gray700,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('${found.length}', style: tx(12, Tw.gray400)),
                ),
                const Spacer(),
                SizedBox(
                  height: 36,
                  child: word.isEmpty && _only == 'All'
                      ? null
                      : WebButton(
                          'Clear filters',
                          onTap: () {
                            _search.clear();
                            setState(() => _only = 'All');
                          },
                          colour: Tw.gray400,
                          weight: FontWeight.w400,
                          padding: const EdgeInsets.all(10),
                        ),
                ),
              ],
            ),
          ),
        ),
        if (!roster.hasValue)
          _Panel(
            bottom: true,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: roster.hasError
                  ? LoadFailed(onRetry: _refresh)
                  : const Column(
                      children: [
                        Shimmer(height: 40),
                        SizedBox(height: 16),
                        Shimmer(height: 40),
                        SizedBox(height: 16),
                        Shimmer(height: 40),
                      ],
                    ),
            ),
          )
        else if (found.isEmpty)
          _Panel(
            bottom: true,
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Text(
                squad.isNotEmpty
                    ? 'No ${me.membersWord} match your search.'
                    : me.coachSport.isNotEmpty
                    ? 'No ${me.coachSport} athletes added yet.'
                    : 'No ${me.membersWord} added yet.',
                textAlign: TextAlign.center,
                style: tx(14, Tw.gray500),
              ),
            ),
          )
        else
          for (final (i, a) in found.indexed)
            _Panel(
              key: ValueKey('row ${a['id']}'),
              bottom: i == found.length - 1,
              child: _Person(
                a,
                gym: me.isGym,
                removing: _removing.contains(a['id']),
                onRemove: () => _remove(a),
              ),
            ),
      ],
    );
  }

  Widget _form(bool gym, String mine) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Label(
          'Add New ${gym ? 'Member' : 'Athlete'}',
          size: 14,
          weight: bold,
          colour: Tw.gray400,
        ),
        const SizedBox(height: 16),
        WebInput(
          controller: _name,
          hint: 'Full name',
          focus: Tw.green500,
          capitals: TextCapitalization.words,
        ),
        const SizedBox(height: 12),
        if (!gym) ...[
          WebSelect<String>(
            value: mine.isEmpty ? _sport : mine,
            name: 'Sport',
            options: sports,
            label: (s) => s,
            onChanged: mine.isEmpty ? (s) => setState(() => _sport = s) : null,
          ),
          const SizedBox(height: 12),
        ],
        WebInput(
          controller: _age,
          hint: 'Age (optional)',
          keyboard: TextInputType.number,
          maxLength: 3,
          focus: Tw.green500,
          onSubmitted: (_) => _add(),
        ),
        const SizedBox(height: 12),
        if (gym) ...[
          Text.rich(
            TextSpan(
              text: 'GOALS',
              children: [
                TextSpan(
                  text: ' · pick one or more',
                  style: tx(10, Tw.gray500, weight: bold),
                ),
              ],
            ),
            style: tx(10, Tw.gray500, weight: black, tracking: widest),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in gymGoals)
                Semantics(
                  selected: _goals.contains(g),
                  child: WebButton(
                    _goals.contains(g) ? '✓ $g' : g,
                    onTap: () => setState(
                      () =>
                          _goals.contains(g) ? _goals.remove(g) : _goals.add(g),
                    ),
                    fill: _goals.contains(g)
                        ? Tw.green500.withValues(alpha: .15)
                        : Tw.gray900,
                    border: _goals.contains(g)
                        ? Tw.green500.withValues(alpha: .4)
                        : Tw.gray600,
                    colour: _goals.contains(g) ? Tw.green400 : Tw.gray400,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (_error != null) ...[WebError(_error!), const SizedBox(height: 12)],
        WebButton(
          _adding ? 'Adding...' : '+ Add ${gym ? 'Member' : 'Athlete'}',
          onTap: _name.text.trim().isEmpty || (gym && _goals.isEmpty)
              ? null
              : _add,
          busy: _adding,
          fill: Tw.green600,
          size: 14,
          weight: black,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ],
    ),
  );
}

class _Counts extends ConsumerWidget {
  const _Counts(this.sport, this.squad, {super.key});

  final String sport;
  final List<Json> squad;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final levels = [
      for (final a in squad)
        Tw.riskKey(
          ref.watch(riskProvider('${a['name']}')).value?['risk_level']
              as String?,
        ),
    ];
    int count(String l) => levels.where((x) => x == l).length;
    Widget box(int value, String label, Color ink, [Color? tint]) => Expanded(
      child: WebCard(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        colour: tint?.withValues(alpha: .1) ?? Tw.gray800,
        border: tint?.withValues(alpha: .2) ?? Tw.gray700,
        child: Column(
          children: [
            Figure(value, style: tx(24, ink, weight: black)),
            const SizedBox(height: 4),
            FittedBox(child: Label(label, size: 12, weight: FontWeight.w400)),
          ],
        ),
      ),
    );
    return Row(
      children: [
        box(squad.length, sport.isEmpty ? 'Total' : sport, Colors.white),
        const SizedBox(width: 12),
        box(count('red'), 'High Risk', Tw.red400, Tw.red500),
        const SizedBox(width: 12),
        box(count('yellow'), 'Caution', Tw.yellow400, Tw.yellow500),
      ],
    );
  }
}

/// One slice of the list card, so a long squad is only built as it scrolls.
class _Panel extends StatelessWidget {
  const _Panel({
    super.key,
    required this.child,
    this.top = false,
    this.bottom = false,
  });

  final Widget child;
  final bool top;
  final bool bottom;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.vertical(
      top: Radius.circular(top ? 16 : 0),
      bottom: Radius.circular(bottom ? 16 : 0),
    );
    return CustomPaint(
      foregroundPainter: _Edges(top: top, bottom: bottom),
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: Tw.gray800,
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}

class _Edges extends CustomPainter {
  const _Edges({required this.top, required this.bottom});

  final bool top;
  final bool bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Tw.gray700
      ..style = PaintingStyle.stroke;
    const r = Radius.circular(16);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          .5,
          top ? .5 : -20,
          size.width - .5,
          bottom ? size.height - .5 : size.height + 20,
          topLeft: top ? r : Radius.zero,
          topRight: top ? r : Radius.zero,
          bottomLeft: bottom ? r : Radius.zero,
          bottomRight: bottom ? r : Radius.zero,
        ),
        line,
      );
    if (!bottom) {
      canvas.drawLine(
        Offset(0, size.height - .5),
        Offset(size.width, size.height - .5),
        line,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Edges old) => old.top != top || old.bottom != bottom;
}

class _Person extends ConsumerWidget {
  const _Person(
    this.athlete, {
    required this.gym,
    required this.removing,
    required this.onRemove,
  });

  final Json athlete;
  final bool gym;
  final bool removing;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = '${athlete['name'] ?? ''}';
    final sport = '${athlete['sport'] ?? ''}';
    final risk = ref.watch(riskProvider(name)).value;
    final level = Tw.riskKey(risk?['risk_level'] as String?);
    final score = risk?['injury_risk_score'];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push(AppRoutes.athlete(name)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 14, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Tw.blue500.withValues(alpha: .2),
                border: Border.all(color: Tw.blue500.withValues(alpha: .3)),
              ),
              child: Text(
                name.isEmpty ? '?' : name[0].toUpperCase(),
                style: tx(14, Tw.blue400, weight: black),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: tx(14, Colors.white, weight: bold)),
                  const SizedBox(height: 2),
                  Text(
                    [
                      '${sportIcon(sport)} ${gym ? 'Goal: $sport' : sport}',
                      if (athlete['age'] != null) 'Age ${athlete['age']}',
                      if (!gym && score != null) 'Risk $score/100',
                    ].join(' · '),
                    style: tx(12, Tw.gray500),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _badge(level),
                ),
                // The site shows this under a mouse. A phone has no mouse.
                WebButton(
                  removing ? '...' : 'Remove',
                  onTap: removing ? null : onRemove,
                  colour: Tw.gray500,
                  weight: FontWeight.w400,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String level) {
    final (text, ink, fill) = switch (level) {
      'green' => ('✅ Low Risk', Tw.green400, Tw.green500),
      'yellow' => ('⚠️ Caution', Tw.yellow400, Tw.yellow500),
      'red' => ('🚨 High Risk', Tw.red400, Tw.red500),
      _ => ('No check-in', Tw.gray400, null),
    };
    return Tag(
      text,
      colour: ink,
      fill: fill?.withValues(alpha: .2) ?? Tw.gray700,
      border: fill?.withValues(alpha: .3) ?? Tw.gray600,
      size: 12,
      tracking: 0,
      upper: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    );
  }
}
