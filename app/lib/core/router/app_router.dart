import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/academy/presentation/academy_screen.dart';
import '../../features/academy/presentation/plan_screen.dart';
import '../../features/athlete/presentation/parent_view_screen.dart';
import '../../features/broadcast/presentation/broadcast_screen.dart';
import '../../features/athlete/presentation/today_screen.dart';
import '../../features/athlete/presentation/weekly_report_screen.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/data/session.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/role_screen.dart';
import '../../features/athlete/presentation/my_profile_screen.dart';
import '../../features/checkin/presentation/checkin_screen.dart';
import '../../features/gym/presentation/floor_screen.dart';
import '../../features/gym/presentation/training_log_screen.dart';
import '../../features/home/presentation/home_shell.dart';
import '../../features/legal/presentation/legal_screen.dart';
import '../../features/messages/presentation/inbox_screen.dart';
import '../../features/messages/presentation/thread_screen.dart';
import '../../features/mindlab/presentation/mindlab_screen.dart';
import '../../features/sessions/presentation/bulk_log_screen.dart';
import '../../features/sessions/presentation/session_planner_screen.dart';
import '../../features/squad/presentation/athlete_profile_screen.dart';
import '../../features/squad/presentation/people_screen.dart';
import '../../features/squad/presentation/sport_filter_screen.dart';
import '../../features/squad/presentation/squad_screen.dart';
import '../../features/vitals/presentation/vitals_screen.dart';
import '../widgets/splash_screen.dart';
import 'app_routes.dart';

final _rootKey = GlobalKey<NavigatorState>();
final _shellKey = GlobalKey<NavigatorState>();

/// Which screen each tab opens depends on the role, so the branches are
/// shared and the leaf decides. One shell, one set of transitions, and no
/// chance of the two sides of the app drifting apart visually.
final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _SessionListenable(ref);
  ref.onDispose(notifier.dispose);

  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: notifier,
    redirect: (context, state) {
      final booted = ref.read(bootProvider).hasValue;
      final session = ref.read(sessionProvider);
      final at = state.matchedLocation;

      if (!booted) return at == AppRoutes.splash ? null : AppRoutes.splash;
      if (session == null) {
        return at == AppRoutes.login ? null : AppRoutes.login;
      }
      if (session.needsRole) {
        return at == AppRoutes.role ? null : AppRoutes.role;
      }
      if (at == AppRoutes.splash ||
          at == AppRoutes.login ||
          at == AppRoutes.role) {
        return AppRoutes.home;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.role,
        builder: (context, state) => const RoleScreen(),
      ),

      StatefulShellRoute.indexedStack(
        parentNavigatorKey: _rootKey,
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellKey,
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) =>
                    const _ByRole(coach: _StaffHome(), athlete: TodayScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.people,
                builder: (context, state) => const _ByRole(
                  coach: PeopleScreen(),
                  athlete: CheckInScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.log,
                builder: (context, state) => const _ByRole(
                  coach: _CoachLog(),
                  athlete: WeeklyReportScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.plan,
                builder: (context, state) => const _ByRole(
                  coach: SessionPlannerScreen(),
                  athlete: MindLabScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.inbox,
                builder: (context, state) => const InboxScreen(),
              ),
            ],
          ),
        ],
      ),

      // Pushed over the tabs.
      GoRoute(
        path: AppRoutes.trainingLog,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const TrainingLogScreen(),
      ),
      GoRoute(
        path: AppRoutes.checkIn,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const CheckInScreen(),
      ),
      GoRoute(
        path: AppRoutes.me,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const MyProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.meditation,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const MindLabScreen(),
      ),
      GoRoute(
        path: AppRoutes.vitals,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const VitalsScreen(),
      ),
      GoRoute(
        path: AppRoutes.academy,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const AcademyScreen(),
      ),
      GoRoute(
        path: AppRoutes.upgrade,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const PlanScreen(),
      ),
      GoRoute(
        path: AppRoutes.broadcast,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const BroadcastScreen(),
      ),
      GoRoute(
        path: AppRoutes.legal,
        parentNavigatorKey: _rootKey,
        builder: (context, state) => const LegalScreen(),
      ),
      GoRoute(
        path: AppRoutes.parent,
        parentNavigatorKey: _rootKey,
        builder: (context, state) =>
            ParentViewScreen(name: state.uri.queryParameters['name'] ?? ''),
      ),
      GoRoute(
        path: '/athlete/:name',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => AthleteProfileScreen(
          name: Uri.decodeComponent(state.pathParameters['name'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/report/:name',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => WeeklyReportScreen(
          name: Uri.decodeComponent(state.pathParameters['name'] ?? ''),
          embedded: false,
        ),
      ),
      GoRoute(
        path: '/sport/:name',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => SportFilterScreen(
          initial: Uri.decodeComponent(state.pathParameters['name'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/inbox/:name',
        parentNavigatorKey: _rootKey,
        builder: (context, state) => ThreadScreen(
          athleteName: Uri.decodeComponent(state.pathParameters['name'] ?? ''),
          embedded: false,
        ),
      ),
    ],
  );
});

/// Picks the screen for whoever is signed in.
class _ByRole extends ConsumerWidget {
  const _ByRole({required this.coach, required this.athlete});

  final Widget coach;
  final Widget athlete;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      (ref.watch(sessionProvider)?.isCoach ?? false) ? coach : athlete;
}

/// A gym's floor and a squad answer different questions, so they are
/// different screens rather than one screen with swapped nouns.
class _StaffHome extends ConsumerWidget {
  const _StaffHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      (ref.watch(sessionProvider)?.isGym ?? false)
      ? const FloorScreen()
      : const SquadScreen();
}

/// A gym reads back what its trainers logged; a sports academy logs one
/// session for the whole squad at once.
class _CoachLog extends ConsumerWidget {
  const _CoachLog();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      (ref.watch(sessionProvider)?.isGym ?? false)
      ? const TrainingLogScreen()
      : const BulkLogScreen();
}

/// Rebuilds the router when the session changes, which is what moves the app
/// between the login screen, the role picker and the tabs.
class _SessionListenable extends ChangeNotifier {
  _SessionListenable(Ref ref) {
    _subs = [
      ref.listen<Session?>(sessionProvider, (_, _) => notifyListeners()),
      ref.listen(bootProvider, (_, _) => notifyListeners()),
    ];
  }

  late final List<ProviderSubscription> _subs;

  @override
  void dispose() {
    for (final s in _subs) {
      s.close();
    }
    super.dispose();
  }
}
