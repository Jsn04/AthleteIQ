import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/appearance.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../../core/widgets/motion.dart' show PressScale;
import '../../../core/widgets/shake.dart';
import '../application/auth_providers.dart';
import '../data/session.dart';
import '../domain/coach_access.dart';

/// Who is holding the phone. The academy is already signed in; this opens
/// the athlete, coach or parent side of it.
class RoleScreen extends ConsumerWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    void open(String role) =>
        showSheet<void>(context, builder: (_) => _SignIn(role: role));
    return AppPage(
      title: "Who's here?",
      sub: me.academyName.isEmpty ? 'Your academy' : me.academyName,
      pacer: false,
      actions: [
        RoundIcon(
          Look.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          label: Look.isDark ? 'Light mode' : 'Dark mode',
          onTap: () => ref
              .read(appearanceProvider.notifier)
              .set(Look.isDark ? ThemeMode.light : ThemeMode.dark),
        ),
      ],
      children: [
        _Athlete(gym: me.isGym, onTap: () => open(Session.roleAthlete)),
        const Gap(12),
        PairGrid(
          children: [
            _Door(
              icon: Icons.sports_rounded,
              colour: Tw.blue500,
              title: me.isGym ? 'Trainer' : 'Coach',
              text: me.isGym ? 'Run the floor' : 'Run the squad',
              onTap: () => open(Session.roleCoach),
            ),
            _Door(
              icon: Icons.family_restroom_rounded,
              colour: Tw.purple500,
              title: 'Parent',
              text: 'Follow your child',
              onTap: () => open(Session.roleParent),
            ),
          ],
        ),
        const Gap(12),
        AppCard(
          padding: const EdgeInsets.all(16),
          onTap: () => context.push(AppRoutes.join),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Tw.emerald500.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.person_add_alt_1_rounded,
                  color: Tw.emerald500,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'New here?',
                      style: tx(16, Tw.ink, weight: bold, height: 1.3),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Create your ${me.memberWord} profile',
                      style: tx(13.5, Tw.gray500),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Tw.gray600),
            ],
          ),
        ),
        const Gap(28),
        Group(
          children: [
            RowTile(
              'Academy and plan',
              icon: Icons.workspace_premium_outlined,
              onTap: () => context.push(AppRoutes.academy),
            ),
            RowTile(
              'Switch academy',
              icon: Icons.swap_horiz_rounded,
              tint: Tw.gray400,
              onTap: () async {
                final yes = await sure(
                  context,
                  title: 'Switch academy?',
                  text: 'You will need the email and password of the next one.',
                  yes: 'Switch',
                );
                if (yes) await ref.read(sessionProvider.notifier).signOut();
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// The way in for most people most days, so it gets the stage.
class _Athlete extends StatelessWidget {
  const _Athlete({required this.gym, required this.onTap});

  final bool gym;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    child: PressScale(
      scale: .98,
      onTap: onTap,
      child: Stage(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                gym
                    ? Icons.fitness_center_rounded
                    : Icons.directions_run_rounded,
                size: 32,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 44),
            Text(
              gym ? "I'm a member" : "I'm an athlete",
              style: tx(
                28,
                Colors.white,
                weight: bold,
                tracking: -.03,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Check in and see your score',
                    style: tx(15, Stage.muted, height: 1.4),
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, color: Colors.white),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _Door extends StatelessWidget {
  const _Door({
    required this.icon,
    required this.colour,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final Color colour;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(18),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: colour.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(icon, size: 25, color: colour),
        ),
        const SizedBox(height: 26),
        Text(
          title,
          style: tx(19, Tw.ink, weight: bold, tracking: -.02, height: 1.25),
        ),
        const SizedBox(height: 2),
        Text(text, style: tx(13.5, Tw.gray500, height: 1.4)),
      ],
    ),
  );
}

class _SignIn extends ConsumerStatefulWidget {
  const _SignIn({required this.role});

  final String role;

  @override
  ConsumerState<_SignIn> createState() => _SignInState();
}

class _SignInState extends ConsumerState<_SignIn> {
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _shake = GlobalKey<ShakeState>();
  bool _busy = false;
  String? _error;

  bool get _coach => widget.role == Session.roleCoach;
  bool get _parent => widget.role == Session.roleParent;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  void _fail(String text) {
    setState(() {
      _busy = false;
      _error = text;
    });
    _shake.currentState?.shake();
  }

  Future<void> _enter() async {
    final me = ref.read(sessionProvider);
    if (me == null || _busy) return;
    final name = _name.text.trim(), password = _password.text.trim();
    if (!_coach && name.isEmpty) {
      return _fail(_parent ? "Enter your child's name." : 'Enter your name.');
    }
    if (!_parent && password.isEmpty) return _fail('Enter your password.');
    final router = GoRouter.of(context);
    final people = ref.read(sessionProvider.notifier);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    if (_coach) {
      final access = CoachAccess.of(password);
      if (access == null) {
        return _fail(
          "That isn't the ${me.staffWord} password. Ask whoever runs the academy.",
        );
      }
      navigator.pop();
      await people.setRole(Session.roleCoach, coachSport: access.sport);
      return router.go(AppRoutes.home);
    }
    if (_parent) {
      navigator.pop();
      await people.setRole(Session.roleParent, athleteName: name);
      return router.go(AppRoutes.home);
    }
    try {
      final who = await ref
          .read(authRepositoryProvider)
          .athleteLogin(
            name: name,
            password: password,
            academyId: me.academyId,
          );
      if (!mounted) return;
      navigator.pop();
      await people.setRole(
        Session.roleAthlete,
        athleteName: who.name,
        sport: who.sport,
      );
      router.go(AppRoutes.home);
    } on ApiException catch (e) {
      if (!mounted) return;
      _fail(
        e.statusCode == 401
            ? "That name and password don't match. If your ${me.staffWord} added you, ask them for your first password."
            : e.message,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    final gym = me?.isGym ?? false;
    final (title, sub) = _coach
        ? (gym ? 'Trainer sign-in' : 'Coach sign-in', 'For academy staff only.')
        : _parent
        ? ("Your child's progress", 'Enter their name as the academy has it.')
        : ('Good to see you', 'Sign in with your own name and password.');
    return Shake(
      key: _shake,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title, sub: sub, poster: true),
          if (!_coach)
            AppInput(
              controller: _name,
              label: _parent ? "Child's name" : 'Full name',
              hint: 'First and last name',
              icon: Icons.person_outline_rounded,
              capitals: TextCapitalization.words,
              action: _parent ? TextInputAction.done : TextInputAction.next,
              onSubmitted: _parent ? (_) => _enter() : null,
            ),
          if (!_coach && !_parent) const SizedBox(height: 16),
          if (!_parent)
            PasswordInput(
              controller: _password,
              label: 'Password',
              hint: _coach ? 'Staff password' : 'Your password',
              onSubmitted: (_) => _enter(),
            ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            FormError(_error!),
          ],
          const SizedBox(height: 22),
          AppButton(
            _busy
                ? 'Signing in'
                : _parent
                ? 'See progress'
                : 'Sign in',
            onTap: _enter,
            busy: _busy,
            fill: Tw.indigo600,
            wide: true,
          ),
          if (!_coach && !_parent) ...[
            const SizedBox(height: 4),
            AppButton(
              'New here? Create your profile',
              onTap: () {
                final router = GoRouter.of(context);
                Navigator.of(context).pop();
                router.push(AppRoutes.join);
              },
              colour: Tw.indigo400,
              wide: true,
            ),
          ],
        ],
      ),
    );
  }
}
