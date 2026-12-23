import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/web/nav.dart';
import '../../../core/web/polling.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
import '../../../core/widgets/shake.dart';
import '../../athlete/application/athlete_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../sessions/presentation/bulk_log_modal.dart';
import '../application/squad_providers.dart';
import 'widgets/athlete_card.dart';
import 'widgets/broadcast_modal.dart';
import 'widgets/portal_header.dart';
import 'widgets/session_time_modal.dart';

/// The coach's page: `/dashboard` on the website.
class CoachDashboardScreen extends ConsumerStatefulWidget {
  const CoachDashboardScreen({super.key});

  @override
  ConsumerState<CoachDashboardScreen> createState() =>
      _CoachDashboardScreenState();
}

class _CoachDashboardScreenState extends ConsumerState<CoachDashboardScreen>
    with Polling {
  DateTime? _read;
  String? _answers;

  @override
  void poll() => refreshSquad(ref);

  @override
  void initState() {
    super.initState();
    ref.listenManual(rosterProvider, (_, now) {
      if (now.hasValue && !now.isLoading) {
        setState(() => _read = DateTime.now());
      }
    });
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

  void _logSession() {
    final present = ref.read(presentProvider);
    if (present.isEmpty) {
      say(
        context,
        'Mark at least one athlete as Present before logging a session.',
      );
      return;
    }
    if (requireAccess(ref)) showBulkLog(context, present);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final roster = ref.watch(rosterProvider);
    final squad = ref.watch(squadProvider);
    final unlocked = ref.watch(unlockedSportsProvider);
    final sport = me.coachSport;

    if (!roster.hasValue && !roster.hasError) {
      return const WebPage(children: [PageSkeleton()]);
    }

    final groups = <String, List<Json>>{};
    for (final a in squad) {
      final name = '${a['sport'] ?? ''}'.trim();
      groups.putIfAbsent(name.isEmpty ? 'General' : name, () => []).add(a);
    }

    return WebPage(
      lazy: true,
      onRefresh: _refresh,
      children: [
        PortalHeader(
          key: const ValueKey('header'),
          role: sport.isEmpty ? 'Admin' : '$sport Coach',
          roleColour: sport.isEmpty ? Tw.purple400 : Tw.blue400,
          academy: me.academyName,
          live: _read,
          links: [
            (
              'Manage Athletes',
              () => context.push(AppRoutes.athletes),
              null,
              true,
            ),
            (
              '📋 Session Planner',
              () => context.push(AppRoutes.planner),
              null,
              true,
            ),
            (
              '🧘 Meditate',
              () => context.push(AppRoutes.meditation),
              null,
              true,
            ),
            ('💬 Messages', () => context.push(AppRoutes.messages), null, true),
            ('📲 Broadcast', () => showBroadcast(context), Tw.green700, true),
            (
              "+ Log Today's Session",
              _logSession,
              Tw.emerald600,
              squad.isNotEmpty,
            ),
          ],
        ),
        const Gap(32),
        _Totals(
          key: const ValueKey('totals'),
          label: sport.isEmpty ? 'Total Athletes' : '$sport Athletes',
        ),
        const Gap(40),
        _Reminder(key: const ValueKey('reminder'), onLog: _logSession),
        if (squad.isEmpty)
          roster.hasValue ? _Nobody(sport: sport) : _Lost(onRetry: _refresh)
        else
          for (final MapEntry(key: name, value: people) in groups.entries) ...[
            _SportHeading(name, people, key: ValueKey('head $name')),
            const Gap(24),
            if (sport.isEmpty && !unlocked.contains(norm(name)))
              _Locked(name, key: ValueKey('lock $name'))
            else
              for (final a in people) ...[
                AthleteCard(a, key: ValueKey('card ${a['id']}')),
                const Gap(16),
              ],
            const Gap(40),
          ],
      ],
    );
  }
}

class _Totals extends ConsumerWidget {
  const _Totals({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final squad = ref.watch(squadProvider);
    final checkins = ref.watch(checkinsProvider);
    final marks = ref.watch(attendanceProvider).value ?? const {};
    var high = 0, caution = 0, active = 0, absent = 0;
    for (final a in squad) {
      switch (ref.watch(verdictProvider('${a['name']}'))) {
        case 'red':
          high++;
        case 'yellow':
          caution++;
      }
      if (checkins.containsKey(norm(a['name']))) active++;
      if (marks[norm(a['name'])] == 'absent') absent++;
    }
    return PairGrid(
      gap: 12,
      children: [
        StatCard(label: label, value: squad.length, colour: Colors.white),
        StatCard(label: 'Active Today', value: active, colour: Tw.emerald400),
        StatCard(label: 'High Risk', value: high, colour: Tw.rose400),
        StatCard(label: 'Caution', value: caution, colour: Tw.amber400),
        StatCard(label: 'Absent Today', value: absent, colour: Tw.gray400),
      ],
    );
  }
}

/// Today's session is over and nobody has written it down.
class _Reminder extends ConsumerWidget {
  const _Reminder({super.key, required this.onLog});

  final VoidCallback onLog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionStatusProvider).value;
    final level = s?['reminder_level'] ?? 'none';
    if (s == null || level == 'none' || s['logged_today'] == true) {
      return const SizedBox.shrink();
    }
    final urgent = level == 'urgent';
    final fill = urgent ? Tw.rose500 : Tw.amber500;
    final ink = urgent ? Tw.rose400 : Tw.amber400;
    final time = s['session_time'];
    final missed = (s['sessions_not_logged'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: WebCard(
        padding: const EdgeInsets.all(16),
        colour: fill.withValues(alpha: .1),
        border: fill.withValues(alpha: .3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PingDot(colour: fill, size: 12),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        urgent
                            ? "Today's session not logged"
                            : "Log today's session",
                        style: tx(14, ink, weight: black),
                      ),
                      Text.rich(
                        TextSpan(
                          text: time is Map
                              ? 'Session was ${time['start']}–${time['end']}'
                              : '',
                          children: [
                            if (missed > 0)
                              TextSpan(
                                text:
                                    '  · $missed session${missed > 1 ? 's' : ''} not logged this week',
                                style: tx(12, Tw.rose400, weight: bold),
                              ),
                          ],
                        ),
                        style: tx(12, Tw.gray500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            WebButton(
              'LOG SESSION NOW',
              onTap: onLog,
              fill: fill,
              colour: urgent ? Colors.white : Tw.gray900,
              weight: black,
              tracking: wider,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
          ],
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
    final verdicts = [
      for (final a in people) ref.watch(verdictProvider('${a['name']}')),
    ];
    final red = verdicts.where((v) => v == 'red').length;
    final yellow = verdicts.where((v) => v == 'yellow').length;
    final active = people
        .where((a) => checkins.containsKey(norm(a['name'])))
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              sport.toUpperCase(),
              style: tx(20, Colors.white, weight: black, tracking: tight),
            ),
            Text(
              '${people.length} athletes · $active checked in',
              style: tx(12, Tw.gray500, weight: FontWeight.w500),
            ),
            if (mine)
              const Tag(
                'Your Sport',
                colour: Tw.emerald400,
                radius: 8,
                weight: black,
                tracking: wider,
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            if (open)
              WebButton(
                '🔒 LOCK',
                onTap: () =>
                    ref.read(unlockedSportsProvider.notifier).lock(sport),
                size: 10,
                radius: 8,
                colour: Tw.gray500,
                border: Tw.gray700,
                tracking: widest,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
          ],
        ),
        if (red > 0 || yellow > 0 || open)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (red > 0)
                  Tag(
                    '$red High Risk',
                    colour: Tw.rose400,
                    weight: black,
                    tracking: wider,
                  ),
                if (yellow > 0)
                  Tag(
                    '$yellow Caution',
                    colour: Tw.amber400,
                    weight: black,
                    tracking: wider,
                  ),
                if (open)
                  WebButton(
                    'FULL VIEW →',
                    onTap: () => context.push(AppRoutes.sport(sport)),
                    size: 10,
                    radius: 99,
                    fill: Tw.gray800,
                    border: Tw.gray700,
                    colour: Tw.gray300,
                    tracking: wider,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// An admin opens each sport by typing its name.
class _Locked extends ConsumerStatefulWidget {
  const _Locked(this.sport, {super.key});

  final String sport;

  @override
  ConsumerState<_Locked> createState() => _LockedState();
}

class _LockedState extends ConsumerState<_Locked> {
  final _text = TextEditingController();
  final _shake = GlobalKey<ShakeState>();
  bool _wrong = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _unlock() {
    if (norm(_text.text) == norm(widget.sport)) {
      FocusManager.instance.primaryFocus?.unfocus();
      ref.read(unlockedSportsProvider.notifier).open(widget.sport);
      return;
    }
    setState(() => _wrong = true);
    _shake.currentState?.shake();
  }

  @override
  Widget build(BuildContext context) => WebCard(
    padding: const EdgeInsets.all(32),
    child: Column(
      children: [
        Text('🔒', style: tx(36, Colors.white)),
        const SizedBox(height: 16),
        Text(
          '${widget.sport} Analytics Locked',
          textAlign: TextAlign.center,
          style: tx(18, Colors.white, weight: bold),
        ),
        const SizedBox(height: 4),
        Text(
          'Enter the sport name to unlock',
          textAlign: TextAlign.center,
          style: tx(14, Tw.gray500),
        ),
        const SizedBox(height: 24),
        Shake(
          key: _shake,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: WebInput(
                    controller: _text,
                    hint: 'Type "${widget.sport}" to unlock',
                    focus: Tw.emerald500,
                    onChanged: (_) {
                      if (_wrong) setState(() => _wrong = false);
                    },
                    onSubmitted: (_) => _unlock(),
                  ),
                ),
                const SizedBox(width: 8),
                WebButton(
                  'Unlock',
                  onTap: _unlock,
                  fill: Tw.emerald600,
                  size: 14,
                ),
              ],
            ),
          ),
        ),
        if (_wrong)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'INCORRECT PASSWORD',
              style: tx(12, Tw.rose400, weight: bold),
            ),
          ),
      ],
    ),
  );
}

class _Nobody extends StatelessWidget {
  const _Nobody({required this.sport});

  final String sport;

  @override
  Widget build(BuildContext context) => WebCard(
    dashed: true,
    padding: const EdgeInsets.all(40),
    child: Column(
      children: [
        Text(
          sport.isEmpty ? 'No athletes found' : 'No $sport athletes found',
          textAlign: TextAlign.center,
          style: tx(20, Colors.white, weight: black),
        ),
        const SizedBox(height: 8),
        Text(
          sport.isEmpty
              ? 'Get started by adding your athlete profiles.'
              : 'No athletes assigned to $sport yet. Ask an admin to add them.',
          textAlign: TextAlign.center,
          style: tx(14, Tw.gray500, weight: FontWeight.w500),
        ),
        if (sport.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: WebButton(
              'Add Athletes',
              onTap: () => context.push(AppRoutes.athletes),
              fill: Tw.blue600,
              size: 16,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            ),
          ),
      ],
    ),
  );
}

class _Lost extends StatelessWidget {
  const _Lost({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => WebCard(
    dashed: true,
    border: Tw.amber500.withValues(alpha: .3),
    padding: const EdgeInsets.all(40),
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PingDot(colour: Tw.amber400, size: 10),
            const SizedBox(width: 12),
            Text('Reconnecting…', style: tx(20, Colors.white, weight: black)),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          "Couldn't reach the server. Retrying automatically.",
          textAlign: TextAlign.center,
          style: tx(14, Tw.gray500, weight: FontWeight.w500),
        ),
        const SizedBox(height: 24),
        WebButton(
          'Retry now',
          onTap: onRetry,
          fill: Tw.blue600,
          size: 16,
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
        ),
      ],
    ),
  );
}
