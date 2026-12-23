import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/ping_dot.dart';
import '../../../core/ui/polling.dart';
import '../../../core/widgets/shake.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../athlete/presentation/widgets/athlete_cards.dart' show LoadFailed;
import '../../auth/application/auth_providers.dart';
import '../../profile/presentation/widgets/athlete_avatar.dart';
import '../application/squad_providers.dart';
import 'widgets/add_athlete.dart';
import 'widgets/athlete_card.dart';
import 'widgets/quick_actions.dart';
import 'widgets/session_time_modal.dart';
import 'widgets/squad_today.dart';

/// A coach's first tab: how the squad is today, who to look at first, and
/// then everybody.
class CoachHomeScreen extends ConsumerStatefulWidget {
  const CoachHomeScreen({super.key});

  @override
  ConsumerState<CoachHomeScreen> createState() => _CoachHomeScreenState();
}

class _CoachHomeScreenState extends ConsumerState<CoachHomeScreen>
    with Polling {
  String? _answers;

  @override
  void poll() => refreshSquad(ref);

  @override
  void initState() {
    super.initState();
    // A verdict only changes when somebody checks in, so the AI is asked
    // again then and not on every poll.
    ref.listenManual(todayProvider, (_, now) {
      if (!now.hasValue || now.isLoading) return;
      final text = jsonEncode(now.value);
      if (_answers != null && _answers != text) refreshVerdicts(ref);
      _answers = text;
    });
    ref.listenManual(sessionStatusProvider, fireImmediately: true, (_, now) {
      final status = now.value;
      if (status == null || now.isLoading || status['session_time'] != null) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _askTime());
    });
  }

  Future<void> _askTime() async {
    if (!mounted ||
        ref.read(askedSessionTimeProvider) ||
        (ref.read(sessionProvider)?.sessionTime ?? '').isNotEmpty ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return;
    }
    ref.read(askedSessionTimeProvider.notifier).done();
    await showSessionTime(context);
  }

  Future<void> _refresh() async {
    poll();
    refreshVerdicts(ref);
    await ref.read(rosterProvider.future).then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final roster = ref.watch(rosterProvider);
    final squad = ref.watch(squadProvider);
    final unlocked = ref.watch(unlockedSportsProvider);
    final sport = me.coachSport;

    final groups = <String, List<Json>>{};
    for (final a in squad) {
      final name = '${a['sport'] ?? ''}'.trim();
      groups.putIfAbsent(name.isEmpty ? 'General' : name, () => []).add(a);
    }

    return AppPage(
      title: me.academyName.isEmpty ? 'Your squad' : me.academyName,
      sub:
          '${DateFormat('EEEE d MMMM').format(DateTime.now())}  ·  ${sport.isEmpty ? 'All sports' : sport}',
      lazy: true,
      onRefresh: _refresh,
      children: [
        if (!roster.hasValue)
          roster.hasError ? LoadFailed(onRetry: _refresh) : const PageSkeleton()
        else if (squad.isEmpty)
          Empty(
            icon: Icons.groups_rounded,
            title: sport.isEmpty
                ? 'Build your squad'
                : 'No $sport athletes yet',
            text: 'Add an athlete yourself, or let them make their own profile from the sign-in page on this phone.',
            action: 'Add an athlete',
            onTap: () => showAddAthlete(context, ref),
          )
        else ...[
          const SquadToday(key: ValueKey('today')),
          const Gap(12),
          const _Reminder(key: ValueKey('reminder')),
          const _LookFirst(key: ValueKey('first')),
          for (final MapEntry(key: name, value: people) in groups.entries) ...[
            const Gap(20),
            _SportHeading(name, people, key: ValueKey('head $name')),
            const Gap(12),
            if (sport.isEmpty && !unlocked.contains(norm(name)))
              _Locked(name, key: ValueKey('lock $name'))
            else
              for (final a in people) ...[
                AthleteCard(a, key: ValueKey('card ${a['id']}')),
                const Gap(12),
              ],
          ],
        ],
      ],
    );
  }
}

/// Today's session is over and nobody has written it down.
class _Reminder extends ConsumerWidget {
  const _Reminder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionStatusProvider).value;
    final level = s?['reminder_level'] ?? 'none';
    if (s == null || level == 'none' || s['logged_today'] == true) {
      return const SizedBox.shrink();
    }
    final fill = level == 'urgent' ? Tw.rose500 : Tw.amber500;
    final time = s['session_time'];
    final missed = (s['sessions_not_logged'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        onTap: () => logSession(context, ref),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: PingDot(colour: fill, size: 11),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Log today's session",
                    style: tx(15, Tw.ink, weight: bold, height: 1.3),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (time is Map)
                        'It ran ${time['start']} to ${time['end']}',
                      if (missed > 0) '$missed missing this week',
                    ].join('  ·  '),
                    style: tx(13, Tw.gray500, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.chevron_right_rounded, color: Tw.gray600),
          ],
        ),
      ),
    );
  }
}

/// Anybody at high risk or on caution, worst first, in a row to swipe.
class _LookFirst extends ConsumerWidget {
  const _LookFirst({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final red = <Json>[], yellow = <Json>[];
    for (final a in ref.watch(squadProvider)) {
      switch (ref.watch(verdictProvider('${a['name']}'))) {
        case 'red':
          red.add(a);
        case 'yellow':
          yellow.add(a);
      }
    }
    final people = [...red, ...yellow];
    if (people.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        const SectionLabel('Look here first'),
        const SizedBox(height: 12),
        SizedBox(
          height: 148,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: people.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _Face(people[i], urgent: i < red.length),
          ),
        ),
      ],
    );
  }
}

class _Face extends ConsumerWidget {
  const _Face(this.athlete, {required this.urgent});

  final Json athlete;
  final bool urgent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = '${athlete['name']}';
    final fill = urgent ? Tw.rose500 : Tw.amber500;
    final danger = ref.watch(riskProvider(name)).value?['injury_risk_score'];
    return SizedBox(
      width: 116,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
        onTap: () => context.push(AppRoutes.athlete(name)),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: Column(
            children: [
              Dial(
                value: danger is num ? danger : 100,
                colour: fill,
                size: 66,
                stroke: 4,
                child: AthleteAvatar(athlete, size: 50),
              ),
              const SizedBox(height: 10),
              Text(
                name.split(' ').first,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tx(14, Tw.ink, weight: semibold, height: 1.25),
              ),
              const SizedBox(height: 2),
              Text(
                danger == null
                    ? (urgent ? 'High risk' : 'Caution')
                    : 'Risk $danger',
                maxLines: 1,
                style: tx(
                  12,
                  urgent ? Tw.rose400 : Tw.amber400,
                  weight: semibold,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SportHeading extends ConsumerWidget {
  const _SportHeading(this.sport, this.people, {super.key});

  final String sport;
  final List<Json> people;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checkins = ref.watch(checkinsProvider);
    final mine = ref.watch(
      sessionProvider.select((s) => s?.coachSport.isNotEmpty ?? false),
    );
    final open =
        !mine && ref.watch(unlockedSportsProvider).contains(norm(sport));
    final active = people
        .where((a) => checkins.containsKey(norm(a['name'])))
        .length;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  sport,
                  style: tx(
                    18,
                    Tw.ink,
                    weight: bold,
                    tracking: -.02,
                    height: 1.3,
                  ),
                ),
              ),
              Text(
                '$active of ${people.length} checked in',
                style: tx(13, Tw.gray500),
              ),
            ],
          ),
        ),
        if (open) ...[
          RoundIcon(
            Icons.lock_open_rounded,
            label: 'Lock $sport',
            size: 36,
            onTap: () => ref.read(unlockedSportsProvider.notifier).lock(sport),
          ),
          RoundIcon(
            Icons.open_in_full_rounded,
            label: 'Open $sport',
            size: 36,
            onTap: () => context.push(AppRoutes.sport(sport)),
          ),
        ],
      ],
    );
  }
}

/// An admin opens each sport by typing its name.
class _Locked extends StatelessWidget {
  const _Locked(this.sport, {super.key});

  final String sport;

  @override
  Widget build(BuildContext context) => Group(
    children: [
      RowTile(
        '$sport is locked',
        icon: Icons.lock_rounded,
        sub: 'Open it to see scores and check-ins',
        onTap: () => showSheet<void>(context, builder: (_) => _Unlock(sport)),
      ),
    ],
  );
}

class _Unlock extends ConsumerStatefulWidget {
  const _Unlock(this.sport);

  final String sport;

  @override
  ConsumerState<_Unlock> createState() => _UnlockState();
}

class _UnlockState extends ConsumerState<_Unlock> {
  final _text = TextEditingController();
  final _shake = GlobalKey<ShakeState>();
  bool _wrong = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _unlock() {
    if (norm(_text.text) != norm(widget.sport)) {
      setState(() => _wrong = true);
      _shake.currentState?.shake();
      return;
    }
    ref.read(unlockedSportsProvider.notifier).open(widget.sport);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHeader(
        'Unlock ${widget.sport}',
        sub: 'Type the name of the sport to open it.',
      ),
      Shake(
        key: _shake,
        child: AppInput(
          controller: _text,
          hint: widget.sport,
          autofocus: true,
          capitals: TextCapitalization.words,
          error: _wrong ? "That isn't it. Try again." : null,
          onChanged: (_) {
            if (_wrong) setState(() => _wrong = false);
          },
          onSubmitted: (_) => _unlock(),
        ),
      ),
      const SizedBox(height: 18),
      AppButton('Unlock', onTap: _unlock, fill: Tw.indigo600, wide: true),
    ],
  );
}
