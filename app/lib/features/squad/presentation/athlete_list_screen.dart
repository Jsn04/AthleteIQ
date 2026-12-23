import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/score_ring.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart';
import '../../auth/application/auth_providers.dart';
import '../../profile/presentation/widgets/athlete_avatar.dart';
import '../application/squad_providers.dart';
import 'widgets/add_athlete.dart';
import 'widgets/athlete_card.dart';
import 'widgets/sport_lock.dart';

/// Everybody in the academy, each with today's answers and score: finding,
/// adding and removing them. A gym keeps short rows, as its home has more.
class AthleteListScreen extends ConsumerStatefulWidget {
  const AthleteListScreen({super.key});

  @override
  ConsumerState<AthleteListScreen> createState() => _AthleteListScreenState();
}

class _AthleteListScreenState extends ConsumerState<AthleteListScreen> {
  final _search = TextEditingController();
  String _only = 'All';
  final _removing = <Object?>{};

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(rosterProvider);
    refreshVerdicts(ref);
    await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
  }

  /// What can be done with one person, behind a long press or the dots.
  Future<void> _more(Json athlete) async {
    final name = '${athlete['name'] ?? ''}';
    final remove = await showSheet<bool>(
      context,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(name, sub: '${athlete['sport'] ?? ''}'),
          Group(
            children: [
              RowTile(
                'Open profile',
                icon: Icons.person_outline_rounded,
                onTap: () => Navigator.of(context).pop(false),
              ),
              RowTile(
                'Remove from the academy',
                icon: Icons.person_remove_outlined,
                danger: true,
                onTap: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ],
      ),
    );
    if (remove == null || !mounted) return;
    if (!remove) {
      context.push(AppRoutes.athlete(name));
      return;
    }
    await _remove(athlete);
  }

  Future<void> _remove(Json athlete) async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    final name = '${athlete['name'] ?? ''}';
    final yes = await sure(
      context,
      title: 'Remove $name?',
      text:
          'They leave your ${me.isGym ? 'gym' : 'squad'} along with all their wellness data.',
      yes: 'Remove',
      danger: true,
    );
    if (!yes || !mounted) return;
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

  List<Widget> _row(Json a, Map<String, Json> checkins, {bool gym = false}) => [
    _Person(
      a,
      key: ValueKey('row ${a['id']}'),
      here: checkins.containsKey(norm(a['name'])),
      gym: gym,
      removing: _removing.contains(a['id']),
      onMore: () => _more(a),
    ),
    const Gap(10),
  ];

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
    final kinds = {
      for (final a in squad)
        if ('${a['sport'] ?? ''}'.isNotEmpty) '${a['sport']}',
    }.toList()..sort();
    final found = [
      for (final a in squad)
        if ('${a['name']}'.toLowerCase().contains(word) &&
            (_only == 'All' || a['sport'] == _only))
          a,
    ];

    final unlocked = ref.watch(unlockedSportsProvider);
    final groups = <String, List<Json>>{};
    for (final a in found) {
      final name = '${a['sport'] ?? ''}'.trim();
      groups.putIfAbsent(name.isEmpty ? 'General' : name, () => []).add(a);
    }

    return AppPage(
      title: me.isGym ? 'Members' : 'Athletes',
      sub: '${squad.length} in all  ·  $active checked in today',
      actions: [
        RoundIcon(
          Icons.person_add_alt_1_rounded,
          label: me.isGym ? 'Add a member' : 'Add an athlete',
          onTap: () => showAddAthlete(context, ref),
        ),
      ],
      lazy: true,
      onRefresh: _refresh,
      children: [
        if (squad.isNotEmpty) ...[
          AppInput(
            key: const ValueKey('search'),
            controller: _search,
            hint: 'Search by name',
            icon: Icons.search_rounded,
            suffix: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    onPressed: _search.clear,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: Tw.gray500,
                    ),
                  ),
          ),
          if (me.coachSport.isEmpty && kinds.length > 1) ...[
            const Gap(12),
            SizedBox(
              key: const ValueKey('kinds'),
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                children: [
                  for (final k in ['All', ...kinds])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Center(
                        child: Choice(
                          k,
                          on: _only == k,
                          onTap: () => setState(() => _only = k),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const Gap(16),
        ],
        if (!roster.hasValue)
          roster.hasError ? LoadFailed(onRetry: _refresh) : const PageSkeleton()
        else if (squad.isEmpty)
          Empty(
            icon: Icons.groups_rounded,
            title: 'Nobody here yet',
            text: 'Add the first ${me.memberWord} to get going.',
            action: me.isGym ? 'Add a member' : 'Add an athlete',
            onTap: () => showAddAthlete(context, ref),
          )
        else if (found.isEmpty)
          const Empty(
            icon: Icons.search_off_rounded,
            title: 'No match',
            text: 'Try a shorter name or another filter.',
          )
        else if (me.isGym)
          for (final a in found) ..._row(a, checkins, gym: true)
        else
          for (final MapEntry(key: name, value: people) in groups.entries) ...[
            SportHeading(name, people, key: ValueKey('head $name')),
            const Gap(12),
            if (me.coachSport.isEmpty && !unlocked.contains(norm(name))) ...[
              LockedSport(name, key: ValueKey('lock $name')),
              const Gap(10),
              for (final a in people) ..._row(a, checkins),
            ] else
              for (final a in people) ...[
                AnimatedOpacity(
                  key: ValueKey('card ${a['id']}'),
                  opacity: _removing.contains(a['id']) ? .4 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: AthleteCard(
                    a,
                    onMore: _removing.contains(a['id']) ? null : () => _more(a),
                  ),
                ),
                const Gap(12),
              ],
            const Gap(10),
          ],
      ],
    );
  }
}

class _Person extends ConsumerWidget {
  const _Person(
    this.athlete, {
    super.key,
    required this.here,
    required this.gym,
    required this.removing,
    required this.onMore,
  });

  final Json athlete;
  final bool here;
  final bool gym;
  final bool removing;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = '${athlete['name'] ?? ''}';
    final level = ref.watch(verdictProvider(name));
    return AnimatedOpacity(
      opacity: removing ? .4 : 1,
      duration: const Duration(milliseconds: 200),
      child: GestureDetector(
        onLongPress: removing ? null : onMore,
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
          onTap: removing
              ? null
              : () {
                  ScoreRing.opened.value = null;
                  context.push(AppRoutes.athlete(name));
                },
          child: Row(
            children: [
              Stack(
                children: [
                  AthleteAvatar(athlete, size: 46),
                  if (here)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Tw.emerald500,
                          shape: BoxShape.circle,
                          border: Border.all(color: Tw.gray800, width: 2.5),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tx(15.5, Tw.ink, weight: semibold, height: 1.35),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      [
                        '${athlete['sport'] ?? ''}',
                        if (athlete['age'] != null) '${athlete['age']}',
                      ].where((t) => t.isNotEmpty).join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tx(13, Tw.gray500),
                    ),
                  ],
                ),
              ),
              if (level != 'unknown' && !gym) ...[
                const SizedBox(width: 8),
                RiskBadge(level),
              ],
              IconButton(
                tooltip: 'More for $name',
                onPressed: removing ? null : onMore,
                icon: Icon(Icons.more_vert_rounded, color: Tw.gray500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
