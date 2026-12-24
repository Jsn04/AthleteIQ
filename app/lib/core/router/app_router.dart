import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/academy/presentation/academy_profile_screen.dart';
import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/data/session.dart';
import '../../features/auth/presentation/role_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/checkin/presentation/checkin_screen.dart';
import '../../features/gym/presentation/training_log_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/messages/presentation/messages_screen.dart';
import '../../features/mindlab/presentation/mindlab_screen.dart';
import '../../features/performance/presentation/team_performance_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/profile/presentation/join_screen.dart';
import '../../features/sessions/presentation/session_planner_screen.dart';
import '../../features/squad/presentation/athlete_list_screen.dart';
import '../../features/squad/presentation/athlete_profile_screen.dart';
import '../../features/squad/presentation/sport_screen.dart';
import '../../features/vitals/presentation/vitals_screen.dart';
import '../widgets/splash_screen.dart';
import 'app_routes.dart';

/// The navigator every page sits on, for whatever has to open a window from
/// above them.
final rootKey = GlobalKey<NavigatorState>();

/// Pages only staff may open. The redirect below turns everyone else away,
/// so a page does not have to check.
const _staffOnly = {
  AppRoutes.athletes,
  AppRoutes.planner,
  AppRoutes.messages,
  AppRoutes.trainingLog,
  AppRoutes.performance,
};

/// Where somebody has to be instead of [at], or null if they may stay.
String? redirectFor({
  required bool booted,
  required Session? session,
  required String at,
}) {
  if (!booted) return at == AppRoutes.splash ? null : AppRoutes.splash;
  if (session == null) {
    return at == AppRoutes.landing ? null : AppRoutes.landing;
  }
  if (session.needsRole) {
    const open = {AppRoutes.role, AppRoutes.academy, AppRoutes.join};
    return open.contains(at) ? null : AppRoutes.role;
  }
  if (at == AppRoutes.splash ||
      at == AppRoutes.landing ||
      at == AppRoutes.role) {
    return AppRoutes.home;
  }
  if (at == AppRoutes.editProfile && !session.isAthlete) return AppRoutes.home;
  final staff =
      _staffOnly.contains(at) ||
      at.startsWith('/messages/') ||
      at.startsWith('/athlete/') ||
      at.startsWith('/sport/');
  return staff && !session.isCoach ? AppRoutes.home : null;
}

final routerProvider = Provider<GoRouter>((ref) {
  final changes = _SessionListenable(ref);
  ref.onDispose(changes.dispose);

  GoRoute page(String path, Widget Function(GoRouterState) build) =>
      GoRoute(path: path, builder: (_, state) => build(state));
  // go_router has already decoded it.
  String name(GoRouterState s) => s.pathParameters['name'] ?? '';

  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: changes,
    redirect: (_, state) => redirectFor(
      booted: ref.read(bootProvider).hasValue,
      session: ref.read(sessionProvider),
      at: state.matchedLocation,
    ),
    routes: [
      page(AppRoutes.splash, (_) => const SplashScreen()),
      page(AppRoutes.landing, (_) => const WelcomeScreen()),
      page(AppRoutes.role, (_) => const RoleScreen()),
      page(AppRoutes.home, (_) => const HomeScreen()),
      page(AppRoutes.join, (_) => const JoinScreen()),
      page(AppRoutes.editProfile, (_) => const EditProfileScreen()),
      page(AppRoutes.checkIn, (_) => const CheckInScreen()),
      page(AppRoutes.meditation, (_) => const MindLabScreen()),
      page(AppRoutes.vitals, (_) => const VitalsScreen()),
      page(AppRoutes.athletes, (_) => const AthleteListScreen()),
      page(AppRoutes.planner, (_) => const SessionPlannerScreen()),
      page(AppRoutes.messages, (_) => const MessagesScreen()),
      page('/messages/:name', (s) => MessagesScreen(initialName: name(s))),
      page(AppRoutes.performance, (_) => const TeamPerformanceScreen()),
      page(AppRoutes.trainingLog, (_) => const TrainingLogScreen()),
      page(AppRoutes.academy, (_) => const AcademyProfileScreen()),
      page('/athlete/:name', (s) => AthleteProfileScreen(name: name(s))),
      page('/sport/:name', (s) => SportScreen(sport: name(s))),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Runs the redirect again when somebody signs in or out.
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
