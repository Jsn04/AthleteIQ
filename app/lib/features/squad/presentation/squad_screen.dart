import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/charts.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/feedback.dart';
import '../../auth/data/session.dart';
import '../application/squad_providers.dart';
import '../data/squad_member.dart';
import 'widgets/squad_tile.dart';

/// The coach's first screen, and the one they will look at every morning:
/// who turned up, how the squad is holding, and who to see before training.
class SquadScreen extends ConsumerStatefulWidget {
  const SquadScreen({super.key});

  @override
  ConsumerState<SquadScreen> createState() => _SquadScreenState();
}

class _SquadScreenState extends ConsumerState<SquadScreen> {
  Band _band = Band.all;
  final _search = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The screen a coach opens at six in the morning should greet them, not
  /// label itself. Which screen it is, is already obvious from the tab bar.
  static String _greeting(String who) {
    final h = DateTime.now().hour;
    final part = h < 12
        ? 'Good morning'
        : h < 17
        ? 'Good afternoon'
        : 'Good evening';
    return '$part, $who';
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final squad = ref.watch(squadProvider);
    final split = ref.watch(squadSplitProvider);
    final flagged = ref.watch(flaggedProvider);
    final sports = ref.watch(sportsProvider);
    final query = _search.text.trim().toLowerCase();

    final members = (squad.value ?? const <SquadMember>[])
        .where(_band.matches)
        .where((m) => query.isEmpty || m.name.toLowerCase().contains(query))
        .toList();

    return AppScaffold(
      header: AppHeader(
        title: _greeting(
          session?.coachName.trim().isNotEmpty == true
              ? session!.coachName.trim().split(' ').first
              : session?.staffWord ?? 'coach',
        ),
        eyebrow: session?.academyName,
        actions: [
          GlassIconButton(
            icon: _searching ? Icons.close_rounded : Icons.search_rounded,
            tooltip: 'Search',
            active: _searching,
            onTap: () => setState(() {
              _searching = !_searching;
              if (!_searching) _search.clear();
            }),
          ),
          // Two actions at most up here. The rest go behind a menu with
          // their names on them: three unlabelled glyphs in a row made
          // the coach guess which one was the parent update.
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Icons.more_horiz_rounded, size: 24),
            onSelected: (choice) => switch (choice) {
              'sport' => context.push(AppRoutes.sport('all')),
              'broadcast' => context.push(AppRoutes.broadcast),
              'mindlab' => context.push(AppRoutes.meditation),
              _ => context.push(AppRoutes.academy),
            },
            itemBuilder: (context) => [
              if (sports.length > 1)
                const PopupMenuItem(value: 'sport', child: Text('By sport')),
              const PopupMenuItem(
                value: 'broadcast',
                child: Text('Parent update'),
              ),
              const PopupMenuItem(value: 'mindlab', child: Text('MindLab')),
              const PopupMenuItem(
                value: 'academy',
                child: Text('Academy settings'),
              ),
            ],
          ),
        ],
      ),
      onRefresh: () async => ref.refresh(squadProvider.future),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, navInset(context)),
        children: [
          if (_searching)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TextField(
                controller: _search,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: AppType.body(15, color: AppColors.ink),
                decoration: InputDecoration(
                  hintText: 'Search by name',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: AppColors.inkMuted,
                    size: 20,
                  ),
                ),
              ),
            ),

          squad.when(
            loading: () => const SkeletonRows(),
            error: (_, _) => ErrorState(
              title: 'Could not load the squad',
              onRetry: () async => ref.refresh(squadProvider.future),
            ),
            data: (all) {
              if (all.isEmpty) {
                return EmptyState(
                  icon: Icons.group_add_rounded,
                  title: 'No ${session?.membersWord ?? 'athletes'} yet',
                  message:
                      'Add your first ${session?.memberWord ?? 'athlete'} and '
                      'they can start checking in tomorrow morning.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_askName(ref, session)) ...[
                    FadeSlideIn(child: const _NameCard()),
                    const SizedBox(height: 12),
                  ],
                  FadeSlideIn(child: _TodayCard(split: split)),
                  if (_insightsDown(all)) ...[
                    const SizedBox(height: 12),
                    NoticeBox(
                      message:
                          'Readiness scores are current. The written insight '
                          'is rate-limited right now.',
                      onRetry: () => ref.invalidate(squadProvider),
                    ),
                  ],
                  if (flagged.isNotEmpty) ...[
                    const SectionTitle('Look at these first'),
                    for (var i = 0; i < flagged.length; i++)
                      FadeSlideIn(
                        index: i,
                        child: _FlaggedRow(member: flagged[i]),
                      ),
                  ],
                  const SizedBox(height: 18),
                  _bandRow(split),
                  const SizedBox(height: 14),
                  if (members.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 26),
                      child: Text(
                        query.isEmpty
                            ? 'Nobody in this band today.'
                            : 'No name matches "$query".',
                        textAlign: TextAlign.center,
                        style: AppType.body(13.5),
                      ),
                    )
                  else
                    // One container with dividers, not one card per
                    // athlete. Twenty identical cards down a page was the
                    // loudest thing about this screen.
                    GroupedSection(
                      children: [
                        for (var i = 0; i < members.length; i++)
                          FadeSlideIn(
                            index: i,
                            child: SquadTile(
                              member: members[i],
                              showSport: sports.length > 1,
                              divider: false,
                              onTap: () => context.push(
                                AppRoutes.athlete(members[i].name),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// Ask a coach what to call them, once, where they will see it. The
  /// greeting says "coach" until they answer, which is fine but cold.
  static bool _askName(WidgetRef ref, Session? session) {
    if (session == null || !session.isCoach) return false;
    if (session.coachName.trim().isNotEmpty) return false;
    return ref.watch(askedCoachNameProvider).value == false;
  }

  /// True when the scores arrived but the written insight did not, for
  /// enough of the squad that it is the list that is odd rather than one
  /// athlete. Said once, here, rather than on every row.
  static bool _insightsDown(List<SquadMember> all) {
    final scored = all.where((m) => m.scored).toList();
    if (scored.length < 3) return false;
    final missing = scored.where((m) => !m.insightAvailable).length;
    return missing >= scored.length / 2;
  }

  Widget _bandRow(
    ({
      int ready,
      int manage,
      int hold,
      int none,
      int waiting,
      int checkedIn,
      int total,
      int average,
    })
    split,
  ) {
    int countFor(Band b) => switch (b) {
      Band.all => split.total,
      Band.ready => split.ready,
      Band.manage => split.manage,
      Band.hold => split.hold,
      Band.noData => split.none,
    };
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: Band.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final b = Band.values[i];
          final selected = b == _band;
          // Inverted neutral when selected, not the band's own status
          // colour: four differently-coloured filled chips above a list
          // that is already colour-coded read as a second legend.
          return FilterChip(
            selected: selected,
            onSelected: (_) {
              HapticFeedback.selectionClick();
              setState(() => _band = b);
            },
            label: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: b.label),
                  TextSpan(
                    text: '  ${countFor(b)}',
                    style: TextStyle(
                      color: selected
                          ? AppColors.onInk.withValues(alpha: 0.65)
                          : AppColors.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The morning summary: how many have answered, the squad average, and the
/// split across the four verdicts.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.split});

  final ({
    int ready,
    int manage,
    int hold,
    int none,
    int waiting,
    int checkedIn,
    int total,
    int average,
  })
  split;

  @override
  Widget build(BuildContext context) {
    final left = split.total - split.checkedIn;
    return AppSurface(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Today',
                          style: AppType.body(
                            15,
                            weight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const LivePill(),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        AnimatedCount(
                          value: split.checkedIn,
                          // The one gradient on this screen, on the one
                          // number the coach came to read.
                          builder: (context, v) => GradientText(
                            '${v.round()}',
                            style: AppType.numeral(46),
                          ),
                        ),
                        Text(
                          ' / ${split.total}',
                          style: AppType.numeral(26, color: AppColors.inkFaint),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      left == 0
                          ? 'Everyone has checked in today.'
                          : 'checked in today · $left to go',
                      style: AppType.body(13),
                    ),
                    const SizedBox(height: 10),
                    // The split underneath counts every athlete's last
                    // check-in, not today's. Without this line a coach
                    // reads "0 of 21" above "13 Ready" and cannot tell
                    // which number is wrong.
                    Text(
                      'Readiness below is from each athlete\'s last '
                      'check-in.',
                      style: AppType.body(11.5, color: AppColors.inkFaint),
                    ),
                  ],
                ),
              ),
              ReadinessRing(
                score: split.average == 0 ? null : split.average,
                size: 104,
                label: 'Squad',
                stroke: 9,
              ),
            ],
          ),
          const SizedBox(height: 18),
          SquadSplit(
            ready: split.ready,
            manage: split.manage,
            hold: split.hold,
            noData: split.none,
            waiting: split.waiting,
          ),
        ],
      ),
    );
  }
}

class _FlaggedRow extends StatelessWidget {
  const _FlaggedRow({required this.member});

  final SquadMember member;

  @override
  Widget build(BuildContext context) {
    final colour = AppColors.forRisk(member.riskLevel);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppSurface(
        onTap: () => context.push(AppRoutes.athlete(member.name)),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        borderColor: colour.withValues(alpha: 0.4),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [colour.withValues(alpha: 0.14), Brand.fill02],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colour.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(Icons.priority_high_rounded, color: colour, size: 20),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.display(19),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    member.verdict.isNotEmpty
                        ? member.verdict
                        : 'Readiness ${member.readiness ?? '—'} — look before training.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(12.5),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}

/// A one-time card asking the coach's name, so the greeting can use it.
class _NameCard extends ConsumerStatefulWidget {
  const _NameCard();

  @override
  ConsumerState<_NameCard> createState() => _NameCardState();
}

class _NameCardState extends ConsumerState<_NameCard> {
  final _controller = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).setCoachName(name);
      await ref.read(askedCoachNameProvider.notifier).markAsked();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppSurface(
    borderColor: AppColors.primary.withValues(alpha: 0.35),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'What should we call you?',
                style: AppType.body(
                  15,
                  weight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
            // Skipping is always allowed, and never asked again.
            TextButton(
              onPressed: () =>
                  ref.read(askedCoachNameProvider.notifier).markAsked(),
              child: Text(
                'Skip',
                style: AppType.body(13, color: AppColors.inkMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'Used in the greeting at the top of this screen.',
          style: AppType.body(12.5),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                style: AppType.body(15, color: AppColors.ink),
                decoration: const InputDecoration(hintText: 'Your name'),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 92,
              child: PrimaryButton(
                label: 'Save',
                height: 48,
                busy: _busy,
                onTap: _save,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
