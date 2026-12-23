import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/training_window.dart';
import '../../squad/application/squad_providers.dart';
import '../../../core/widgets/loader.dart';

/// The academy's own page: who you are signed in as, what the plan allows,
/// when the squad trains, and the way out.
class AcademyScreen extends ConsumerWidget {
  const AcademyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session == null) return const SizedBox.shrink();
    final squad = ref.watch(squadProvider).value ?? const [];
    final left = session.trialDaysLeft;

    return AppScaffold(
      header: const AppHeader(
        title: 'Academy',
        eyebrow: 'Settings',
        back: true,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
        children: [
          AppSurface(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppLockup(size: 40),
                const SizedBox(height: 18),
                Text(
                  session.academyName.toUpperCase(),
                  style: AppType.display(26),
                ),
                const SizedBox(height: 4),
                Text(
                  '${session.isGym ? 'Gym' : 'Sports academy'} · '
                  'Signed in as ${session.isCoach ? session.staffWord : session.athleteName}',
                  style: AppType.body(13),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    SoftPill(
                      label: session.plan == 'paid'
                          ? 'Paid plan'
                          : 'Free trial',
                      color: session.plan == 'paid'
                          ? AppColors.success
                          : AppColors.warning,
                      dot: true,
                    ),
                    const SizedBox(width: 8),
                    if (session.isCoach)
                      SoftPill(label: '${squad.length} on the roster'),
                  ],
                ),
              ],
            ),
          ),
          if (session.isCoach && session.plan != 'paid') ...[
            const SizedBox(height: 14),
            AppSurface(
              borderColor: AppColors.warning.withValues(alpha: 0.4),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.warning.withValues(alpha: 0.12),
                  Brand.fill02,
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    left == null
                        ? 'TRIAL'
                        : left <= 0
                        ? 'TRIAL ENDED'
                        : '$left ${left == 1 ? 'DAY' : 'DAYS'} LEFT',
                    style: AppType.display(22, color: AppColors.warning),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    left != null && left <= 0
                        ? 'Check-ins and reports are paused until the academy '
                              'is on a plan.'
                        : 'Everything is open during the trial. Pick a plan '
                              'before it ends and nothing stops.',
                    style: AppType.body(13),
                  ),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: 'See plans',
                    colour: AppColors.warning,
                    icon: Icons.open_in_new_rounded,
                    onTap: () => context.push(AppRoutes.upgrade),
                  ),
                ],
              ),
            ),
          ],
          if (session.isCoach) _CoachNameRow(),
          if (session.isCoach) _SessionTimeRow(),
          GroupedSection(
            title: 'App',
            children: [
              ListRow(
                icon: Icons.self_improvement_rounded,
                title: 'MindLab',
                iconColour: Brand.violet,
                subtitle: 'Guided breathing, body scan and visualisation',
                onTap: () => context.push(AppRoutes.meditation),
              ),
              ListRow(
                icon: Icons.monitor_heart_rounded,
                title: 'Vitals scan',
                iconColour: Brand.teal,
                subtitle: 'Resting heart rate from the camera',
                onTap: () => context.push(AppRoutes.vitals),
              ),
              ListRow(
                icon: Icons.gavel_rounded,
                title: 'Legal',
                iconColour: Brand.slate,
                subtitle: 'Terms, privacy, refunds',
                onTap: () => context.push(AppRoutes.legal),
              ),
              ListRow(
                icon: Icons.language_rounded,
                title: 'Website',
                iconColour: Brand.sky,
                subtitle: AppConfig.siteUrl.replaceFirst('https://', ''),
                trailing: Icon(
                  Icons.open_in_new_rounded,
                  size: 17,
                  color: AppColors.inkFaint,
                ),
                onTap: () => launchUrl(
                  Uri.parse(AppConfig.siteUrl),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
          GroupedSection(
            title: 'Session',
            footer:
                'Signing out clears this academy from the phone. '
                'Your data stays on the server.',
            children: [
              ListRow(
                icon: Icons.swap_horiz_rounded,
                title: 'Switch role',
                iconColour: Brand.teal,
                subtitle: 'Back to coach or athlete',
                onTap: () async {
                  await ref.read(sessionProvider.notifier).clearRole();
                  if (context.mounted) context.go(AppRoutes.role);
                },
              ),
              ListRow(
                icon: Icons.logout_rounded,
                title: 'Sign out',
                destructive: true,
                onTap: () async {
                  final sure = await confirm(
                    context,
                    title: 'Sign out?',
                    message:
                        'You will need the academy password again to '
                        'get back in.',
                    confirmLabel: 'Sign out',
                    destructive: true,
                  );
                  if (!sure) return;
                  await ref.read(sessionProvider.notifier).signOut();
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Text('AthleteIQ · v1.0.0', style: AppType.eyebrow(size: 10)),
          ),
        ],
      ),
    );
  }
}

/// When the squad usually trains. The backend uses it to decide when the
/// check-in reminder goes out, so it is worth one row here.
/// What the coach is called, so the squad screen can greet them by name.
class _CoachNameRow extends ConsumerStatefulWidget {
  @override
  ConsumerState<_CoachNameRow> createState() => _CoachNameRowState();
}

class _CoachNameRowState extends ConsumerState<_CoachNameRow> {
  bool _busy = false;

  Future<void> _edit() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    final controller = TextEditingController(text: session.coachName);
    final entered = await showAppSheet<String>(
      context,
      title: 'Your name',
      child: Builder(
        builder: (sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Used to greet you on the squad screen. Nobody else sees it.',
              style: AppType.body(13.5),
            ),
            const SizedBox(height: AppSpace.md),
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              style: AppType.body(15, color: AppColors.ink),
              decoration: const InputDecoration(hintText: 'Jinesh'),
              onSubmitted: (v) => Navigator.of(sheetContext).pop(v),
            ),
            const SizedBox(height: AppSpace.lg),
            PrimaryButton(
              label: 'Save',
              onTap: () => Navigator.of(sheetContext).pop(controller.text),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (entered == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).setCoachName(entered.trim());
      if (mounted) showToast(context, 'Saved.');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = ref.watch(sessionProvider)?.coachName ?? '';
    return GroupedSection(
      title: 'You',
      children: [
        ListRow(
          icon: Icons.person_rounded,
          title: 'Your name',
          iconColour: Brand.violet,
          value: name,
          placeholder: 'Not set',
          trailing: _busy ? const BoltLoader(size: 20) : null,
          onTap: _busy ? null : _edit,
        ),
      ],
    );
  }
}

class _SessionTimeRow extends ConsumerStatefulWidget {
  @override
  ConsumerState<_SessionTimeRow> createState() => _SessionTimeRowState();
}

class _SessionTimeRowState extends ConsumerState<_SessionTimeRow> {
  bool _busy = false;

  Future<void> _pick() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    final current =
        TrainingWindow.parse(session.sessionTime) ??
        const TrainingWindow(
          TimeOfDay(hour: 17, minute: 0),
          TimeOfDay(hour: 19, minute: 0),
        );

    final start = await showTimePicker(
      context: context,
      initialTime: current.start,
      helpText: 'Training starts',
    );
    if (start == null || !mounted) return;
    final end = await showTimePicker(
      context: context,
      initialTime: current.end,
      helpText: 'Training ends',
    );
    if (end == null) return;
    final window = TrainingWindow(start, end);

    setState(() => _busy = true);
    try {
      await ref
          .read(apiProvider)
          .post(
            '/wellness/session-time',
            // The endpoint reads `start` and `end` at the top level. The
            // old body wrapped a single time in `session_time`, matched
            // nothing there, and so saved the server's defaults every
            // time the coach picked something.
            window.body,
            query: {'academy_id': session.academyId},
          );
      await ref.read(sessionProvider.notifier).setSessionTime(window.stored);
      if (mounted) showToast(context, 'Training time saved.');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final window = TrainingWindow.parse(
      ref.watch(sessionProvider)?.sessionTime,
    );
    return GroupedSection(
      title: 'Training',
      footer:
          'The evening reminder goes out before this time, so an athlete '
          'answers about the session they just did.',
      children: [
        ListRow(
          icon: Icons.schedule_rounded,
          title: 'Usual training time',
          iconColour: Brand.indigoLight,
          value: window == null ? '' : window.label(context),
          placeholder: 'Not set',
          trailing: _busy ? const BoltLoader(size: 20) : null,
          onTap: _busy ? null : _pick,
        ),
      ],
    );
  }
}
