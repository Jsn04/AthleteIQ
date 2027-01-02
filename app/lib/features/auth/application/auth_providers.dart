import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/passes.dart';
import '../data/auth_repository.dart';
import '../data/session.dart';

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(ref.watch(apiProvider)),
);

/// The signed-in session, or null. Null means the login screen.
class SessionNotifier extends Notifier<Session?> {
  @override
  Session? build() {
    listenSelf((_, next) {
      Passes.academy = next?.academyPass ?? '';
      Passes.person = next?.pass ?? '';
    });
    Passes.expired = _expired;
    Passes.renewed = (pass) async {
      final next = state?.copyWith(pass: pass);
      if (next == null) return;
      state = next;
      await next.save();
    };
    return null;
  }

  /// Back to saying who they are, or to the academy's own sign-in when that
  /// is what the server no longer takes.
  Future<void> _expired() =>
      (state?.pass ?? '').isEmpty ? signOut() : clearRole();

  /// Read back whatever was stored last time the app ran.
  Future<void> restore() async => state = await Session.load();

  Future<void> signIn(Session session) async {
    await session.save();
    state = session;
  }

  Future<void> signOut() async {
    await Session.clear();
    state = null;
  }

  /// Picking staff or athlete once the academy is already in.
  Future<void> setRole(
    String role, {
    String athleteName = '',
    String sport = '',
    String coachSport = '',
    bool firstPassword = false,
    String? pass,
  }) async {
    final current = state;
    if (current == null) return;
    final next = current.copyWith(
      role: role,
      athleteName: athleteName.isEmpty ? current.athleteName : athleteName,
      sport: sport.isEmpty ? current.sport : sport,
      coachSport: coachSport,
      firstPassword: firstPassword,
      pass: pass,
    );
    await next.save();
    state = next;
  }

  /// Back to the role picker without losing the academy session.
  Future<void> clearRole() async {
    final current = state;
    if (current == null) return;
    final next = Session(
      academyId: current.academyId,
      academyName: current.academyName,
      academyType: current.academyType,
      plan: current.plan,
      trialEndsAt: current.trialEndsAt,
      sessionTime: current.sessionTime,
      coachName: current.coachName,
      academyPass: current.academyPass,
    );
    await next.save();
    state = next;
  }

  /// The first password has been swapped for one of their own.
  Future<void> choseOwnPassword() async {
    final current = state;
    if (current == null) return;
    final next = current.copyWith(firstPassword: false);
    await next.save();
    state = next;
  }

  Future<void> setCoachName(String name) async {
    final current = state;
    if (current == null) return;
    final saved = await ref
        .read(authRepositoryProvider)
        .setCoachName(current.academyId, name);
    final next = current.copyWith(coachName: saved);
    await next.save();
    state = next;
  }

  Future<void> setSessionTime(String? time) async {
    final current = state;
    if (current == null) return;
    final next = current.copyWith(sessionTime: time);
    await next.save();
    state = next;
  }
}

/// Whether the backend answered just now.
///
/// The landing page shows a "System online" pill from this. It is a real
/// check rather than the ambient reachability flag, because the landing
/// page makes no other request and that flag would still be at its default.
final backendHealthProvider = FutureProvider.autoDispose<bool>((ref) async {
  try {
    await ref.watch(apiProvider).get('/health');
    return true;
  } catch (_) {
    return false;
  }
});

/// Counts for the sign-in screen. Autodisposed: it is read once, on a
/// screen nobody returns to after signing in.
final platformCountsProvider =
    FutureProvider.autoDispose<({int academies, int athletes})?>(
      (ref) => ref.watch(authRepositoryProvider).platformCounts(),
    );

final sessionProvider = NotifierProvider<SessionNotifier, Session?>(
  SessionNotifier.new,
);

/// True once the stored session has been read, so the splash can step aside.
final bootProvider = FutureProvider<void>((ref) async {
  await ref.read(sessionProvider.notifier).restore();
});

/// Convenience reads used all over the app.
final isCoachProvider = Provider(
  (ref) => ref.watch(sessionProvider)?.isCoach ?? false,
);
final isGymProvider = Provider(
  (ref) => ref.watch(sessionProvider)?.isGym ?? false,
);

/// The first coach password, on the phone that has just set an academy up and
/// only until a coach signs in. Nobody else is ever shown it.
class FirstCoachPassword extends AsyncNotifier<String?> {
  static const _key = 'new_academy_coach_password';

  @override
  Future<String?> build() async {
    final id = ref.watch(sessionProvider.select((s) => s?.academyId));
    final kept = (await SharedPreferences.getInstance()).getStringList(_key);
    return kept != null && kept.length == 2 && kept[0] == id ? kept[1] : null;
  }

  static Future<void> keep(String academyId, String password) async =>
      (await SharedPreferences.getInstance()).setStringList(_key, [
        academyId,
        password,
      ]);

  Future<void> used() async {
    state = const AsyncData(null);
    await (await SharedPreferences.getInstance()).remove(_key);
  }
}

final firstCoachPasswordProvider =
    AsyncNotifierProvider<FirstCoachPassword, String?>(FirstCoachPassword.new);

/// Whether the coach has been asked what to call them.
///
/// Separate from whether the name is set: somebody who skips the card
/// should not be asked again every time they open the app, and the
/// greeting falls back to "coach" quite happily.
class AskedCoachName extends AsyncNotifier<bool> {
  static const _key = 'asked_coach_name';

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  Future<void> markAsked() async {
    state = const AsyncData(true);
    final p = await SharedPreferences.getInstance();
    await p.setBool(_key, true);
  }
}

final askedCoachNameProvider = AsyncNotifierProvider<AskedCoachName, bool>(
  AskedCoachName.new,
);
