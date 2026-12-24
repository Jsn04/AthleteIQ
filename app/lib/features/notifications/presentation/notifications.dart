import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../auth/application/auth_providers.dart';
import '../application/checkin_reminder.dart';
import '../application/push_service.dart';

/// Explains the alerts before Android asks its own question, once per phone,
/// the first time somebody who gets them reaches home with them off.
class AskForNotifications extends ConsumerStatefulWidget {
  const AskForNotifications({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AskForNotifications> createState() =>
      _AskForNotificationsState();
}

class _AskForNotificationsState extends ConsumerState<AskForNotifications> {
  static const _key = 'notifications_explained';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    final allowed = await ref.read(pushServiceProvider).hasPermission();
    if (!mounted) return;
    ref.read(pushStatusProvider.notifier).allowed(allowed);
    if (allowed != false) return;
    final store = await SharedPreferences.getInstance();
    if (store.getBool(_key) ?? false) return;
    // Home shows first, and anything it asks is answered first.
    while (true) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent ?? true) break;
    }
    await store.setBool(_key, true);
    if (!mounted) return;
    final yes = await showSheet<bool>(context, builder: (_) => const _Why());
    if (yes == true && mounted) await turnOnNotifications(context, ref);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Asks Android, and points to the phone's settings when it won't ask again.
Future<void> turnOnNotifications(BuildContext context, WidgetRef ref) async {
  final push = ref.read(pushServiceProvider);
  final ok = await push.requestPermission();
  ref.read(pushStatusProvider.notifier).allowed(ok);
  if (ok) {
    HapticFeedback.mediumImpact();
    return;
  }
  if (!context.mounted) return;
  final open = await sure(
    context,
    title: 'Notifications are off',
    text: "Your phone is holding back AthleteIQ's alerts. You can allow them in its settings, now or later.",
    yes: 'Open settings',
  );
  if (open && context.mounted) await _settings(context, ref);
}

Future<void> _settings(BuildContext context, WidgetRef ref) async {
  if (await ref.read(pushServiceProvider).openSettings()) return;
  if (!context.mounted) return;
  await say(
    context,
    "Open your phone's Settings, then Apps, AthleteIQ, Notifications.",
  );
}

/// Whether alerts reach this phone, and how to change that.
class NotificationsCard extends ConsumerStatefulWidget {
  const NotificationsCard({super.key});

  @override
  ConsumerState<NotificationsCard> createState() => _NotificationsCardState();
}

class _NotificationsCardState extends ConsumerState<NotificationsCard> {
  bool _busy = false;

  Future<void> _tap(PushState now) async {
    if (_busy) return;
    if (now.on) return _settings(context, ref);
    setState(() => _busy = true);
    now.allowed == true
        ? await ref.read(pushServiceProvider).retry()
        : await turnOnNotifications(context, ref);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(pushStatusProvider);
    final gym = ref.watch(isGymProvider);
    final athlete = ref.watch(sessionProvider)?.isAthlete ?? false;
    final stuck = now.allowed == true && !now.registered;
    return Group(
      title: 'Notifications',
      children: [
        RowTile(
          'Phone alerts',
          icon: now.on
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          tint: now.on ? Tw.emerald400 : Tw.amber400,
          sub: stuck
              ? "This phone isn't connected for alerts yet"
              : athlete
              ? 'Messages from your ${gym ? 'trainer' : 'coach'}'
              : '${gym ? 'Member' : 'Athlete'} messages and injury risk',
          trailing: _busy
              ? const Spinner(size: 18)
              : Text(
                  now.on
                      ? 'On'
                      : stuck
                      ? 'Try again'
                      : 'Turn on',
                  style: tx(
                    14,
                    now.on ? Tw.emerald400 : Tw.indigo400,
                    weight: semibold,
                  ),
                ),
          onTap: () => _tap(now),
        ),
        if (athlete) const _ReminderRow(),
      ],
    );
  }
}

/// The daily reminder to check in, and when it comes.
class _ReminderRow extends ConsumerWidget {
  const _ReminderRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(pushStatusProvider.select((s) => s.allowed)) == true;
    final at = ref.watch(reminderTimeProvider);
    final live = on && at != null;
    return RowTile(
      'Check-in reminder',
      icon: Icons.alarm_rounded,
      tint: live ? Tw.emerald400 : Tw.gray400,
      sub: on ? null : 'Turn on phone alerts first',
      trailing: Text(
        live ? at.format(context) : 'Off',
        style: tx(14, live ? Tw.emerald400 : Tw.gray500, weight: semibold),
      ),
      onTap: on
          ? () => showSheet<void>(context, builder: (_) => const _Reminder())
          : null,
    );
  }
}

class _Reminder extends ConsumerWidget {
  const _Reminder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now =
        ref.watch(reminderSettingsProvider).value ?? const ReminderChoice();
    final usual = beforeTraining(ref.watch(trainingTimeProvider).value);
    void choose(ReminderChoice c) =>
        ref.read(reminderSettingsProvider.notifier).choose(c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader(
          'Check-in reminder',
          sub: "Once a day, and not on days you've already checked in. Your phone may show it a little late to save battery.",
        ),
        Group(
          children: [
            for (final (label, sub, picked, onTap) in [
              (
                'Before training',
                'Around ${usual.format(context)}',
                now.on && now.at == null,
                () => choose(const ReminderChoice()),
              ),
              (
                'At a time I pick',
                now.on && now.at != null
                    ? 'Around ${now.at!.format(context)}'
                    : 'Choose any time',
                now.on && now.at != null,
                () async {
                  final got = await showTimePicker(
                    context: context,
                    initialTime: now.at ?? usual,
                  );
                  if (got != null) choose(ReminderChoice(at: got));
                },
              ),
              (
                'Off',
                'No reminder',
                !now.on,
                () => choose(ReminderChoice(on: false, at: now.at)),
              ),
            ])
              Semantics(
                selected: picked,
                child: RowTile(
                  label,
                  icon: picked
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  tint: picked ? Tw.indigo400 : Tw.gray500,
                  sub: sub,
                  trailing: const SizedBox.shrink(),
                  onTap: onTap,
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        AppButton(
          'Done',
          onTap: () => Navigator.of(context).pop(),
          fill: Tw.indigo600,
          wide: true,
        ),
      ],
    );
  }
}

/// What the alerts are for, with one to look at.
class _Why extends ConsumerWidget {
  const _Why();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.watch(isGymProvider);
    final athlete = ref.watch(sessionProvider)?.isAthlete ?? false;
    final staff = gym ? 'trainer' : 'coach';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        // A sample, like the ones they will get.
        ExcludeSemantics(
          child: AppCard(
            colour: Tw.gray850,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const LogoMark(size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('AthleteIQ  ·  now', style: tx(12, Tw.gray500)),
                      const SizedBox(height: 2),
                      Text(
                        athlete ? 'Time to check in' : 'Asha needs a look',
                        style: tx(15, Tw.ink, weight: semibold, height: 1.3),
                      ),
                      Text(
                        athlete
                            ? 'Four quick questions, so your $staff knows how you are.'
                            : 'Ready to train: 48/100 today. Injury risk is high.',
                        style: tx(13, Tw.gray400, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Turn on notifications',
          textAlign: TextAlign.center,
          style: tx(23, Tw.ink, weight: bold, tracking: tight, height: 1.3),
        ),
        const SizedBox(height: 8),
        Text(
          athlete
              ? "We'll remind you to check in before training, and tell you when your $staff writes. Nothing else."
              : "We'll tell you when ${gym ? 'a member' : 'an athlete'} sends a message, is run down, or looks at risk of injury. Nothing else.",
          textAlign: TextAlign.center,
          style: tx(15, Tw.gray400, height: 1.5),
        ),
        const SizedBox(height: 24),
        AppButton(
          'Turn on notifications',
          onTap: () => Navigator.of(context).pop(true),
          fill: Tw.indigo600,
          wide: true,
        ),
        const SizedBox(height: 10),
        AppButton(
          'Not now',
          onTap: () => Navigator.of(context).pop(false),
          colour: Tw.gray400,
          wide: true,
        ),
      ],
    );
  }
}
