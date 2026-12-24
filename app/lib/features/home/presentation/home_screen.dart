import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/ui/tab_shell.dart';
import '../../../core/widgets/splash_screen.dart';
import '../../athlete/presentation/parent_view_screen.dart';
import '../../athlete/presentation/progress_screen.dart';
import '../../athlete/presentation/today_screen.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';
import '../../gym/presentation/gym_trainer_screen.dart';
import '../../messages/application/messages_providers.dart';
import '../../messages/presentation/messages_screen.dart';
import '../../mindlab/presentation/mindlab_screen.dart';
import '../../notifications/presentation/notifications.dart';
import '../../profile/presentation/account_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../squad/presentation/athlete_list_screen.dart';
import '../../squad/presentation/coach_home_screen.dart';
import '../../squad/presentation/widgets/quick_actions.dart';

/// The tabs for whoever is signed in.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _mindLab = ShellTab(
    label: 'MindLab',
    icon: Icons.self_improvement_rounded,
    active: Icons.self_improvement_rounded,
    page: MindLabScreen(),
  );
  static const _account = ShellTab(
    label: 'Account',
    icon: Icons.person_outline_rounded,
    active: Icons.person_rounded,
    page: AccountScreen(),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    if (me == null || me.needsRole) return const SplashScreen();
    final shell = TabShell(
      // Somebody else signing in starts on a fresh first tab.
      key: ValueKey((me.role, me.athleteName, me.coachSport)),
      tabs: _tabs(ref, me),
      action: me.isParent
          ? null
          : me.isCoach
          ? ShellAction(
              label: 'Quick actions',
              icon: Icons.add_rounded,
              onTap: () => showQuickActions(context, ref),
            )
          : ShellAction(
              label: 'Check in',
              icon: Icons.bolt_rounded,
              onTap: () => context.push(AppRoutes.checkIn),
            ),
    );
    // Only a coach is sent alerts.
    return me.isCoach ? AskForNotifications(child: shell) : shell;
  }

  List<ShellTab> _tabs(WidgetRef ref, Session me) => [
    if (me.isParent) ...[
      const ShellTab(
        label: 'Today',
        icon: Icons.favorite_border_rounded,
        active: Icons.favorite_rounded,
        page: ParentViewScreen(),
      ),
      _mindLab,
      _account,
    ] else if (me.isCoach) ...[
      ShellTab(
        label: 'Home',
        icon: Icons.home_outlined,
        active: Icons.home_rounded,
        page: me.isGym ? const GymTrainerScreen() : const CoachHomeScreen(),
      ),
      ShellTab(
        label: me.isGym ? 'Members' : 'Athletes',
        icon: Icons.groups_outlined,
        active: Icons.groups_rounded,
        page: const AthleteListScreen(),
      ),
      ShellTab(
        label: 'Inbox',
        icon: Icons.chat_bubble_outline_rounded,
        active: Icons.chat_bubble_rounded,
        page: const MessagesScreen(),
        badge: ref.watch(unreadCountProvider),
      ),
      _account,
    ] else ...const [
      ShellTab(
        label: 'Today',
        icon: Icons.donut_large_outlined,
        active: Icons.donut_large_rounded,
        page: TodayScreen(),
      ),
      ShellTab(
        label: 'Performance',
        icon: Icons.insights_rounded,
        active: Icons.insights_rounded,
        page: ProgressScreen(),
      ),
      _mindLab,
      ShellTab(
        label: 'Profile',
        icon: Icons.person_outline_rounded,
        active: Icons.person_rounded,
        page: ProfileScreen(),
      ),
    ],
  ];
}
