import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/appearance.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/widgets/motion.dart' show PressScale, stillness;
import '../../../core/widgets/shake.dart';
import '../application/auth_providers.dart';
import '../data/session.dart';
import '../domain/coach_access.dart';

/// Who is holding the phone. The academy is already signed in; this opens
/// the athlete, coach or parent side of it, each from its own lane.
class RoleScreen extends ConsumerWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    Future<void> open(String role) =>
        showSheet<void>(context, builder: (_) => _SignIn(role: role));
    final lanes = [
      (
        me.isGym ? 'Member' : 'Athlete',
        'Check in and see your score',
        Session.roleAthlete,
      ),
      (
        me.isGym ? 'Trainer' : 'Coach',
        me.isGym ? 'See how your members are doing' : 'See who is ready today',
        Session.roleCoach,
      ),
      ('Parent', "Follow your child's progress", Session.roleParent),
    ];
    return Scaffold(
      backgroundColor: Tw.gray900,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Academy(me),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                      child: Semantics(
                        header: true,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'PICK YOUR LANE',
                            semanticsLabel: 'Pick your lane',
                            textScaler: TextScaler.noScaling,
                            style: score(54, Tw.ink, tracking: .02),
                          ),
                        ),
                      ),
                    ),
                    for (final (i, (title, text, role)) in lanes.indexed)
                      Expanded(
                        flex: i == 0 ? 6 : 5,
                        child: _Lane(
                          at: i,
                          title: title,
                          text: text,
                          onTap: () => open(role),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
                      child: Column(
                        children: [
                          AppButton(
                            'New here? Create your profile',
                            onTap: () => context.push(AppRoutes.join),
                            fill: Tw.gray800,
                            wide: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Whose phone this is, and everything to do with the academy behind it.
class _Academy extends ConsumerWidget {
  const _Academy(this.me);

  final Session me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = me.academyName.isEmpty ? 'Your academy' : me.academyName;
    return Semantics(
      button: true,
      label: '$name, academy menu',
      excludeSemantics: true,
      child: PressScale(
        scale: .98,
        onTap: () => _menu(context, ref, name),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
          child: Row(
            children: [
              const LogoMark(size: 38),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tx(17, Tw.ink, weight: bold, tracking: -.01),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.expand_more_rounded, size: 24, color: Tw.gray500),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, String name) async {
    final dark = Look.isDark;
    final pick = await showSheet<String>(
      context,
      builder: (context) {
        void go(String what) => Navigator.of(context).pop(what);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(name),
            Group(
              children: [
                RowTile(
                  'Academy and plan',
                  icon: Icons.workspace_premium_outlined,
                  onTap: () => go('plan'),
                ),
                RowTile(
                  dark ? 'Light mode' : 'Dark mode',
                  icon: dark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  onTap: () => go('look'),
                ),
                RowTile(
                  'Switch academy',
                  icon: Icons.swap_horiz_rounded,
                  tint: Tw.gray400,
                  onTap: () => go('switch'),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (!context.mounted) return;
    switch (pick) {
      case 'plan':
        await context.push(AppRoutes.academy);
      case 'look':
        await ref
            .read(appearanceProvider.notifier)
            .set(dark ? ThemeMode.light : ThemeMode.dark);
      case 'switch':
        final yes = await sure(
          context,
          title: 'Switch academy?',
          text: 'You will need the email and password of the next one.',
          yes: 'Switch',
        );
        if (yes) await ref.read(sessionProvider.notifier).signOut();
    }
  }
}

/// One lane of the track. The start lines are staggered, as on a real bend,
/// and a tap sends a light down the lane before it opens.
class _Lane extends StatefulWidget {
  const _Lane({
    required this.at,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final int at;
  final String title;
  final String text;
  final Future<void> Function() onTap;

  @override
  State<_Lane> createState() => _LaneState();
}

class _LaneState extends State<_Lane> with TickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 800 + widget.at * 170),
  );
  late final _lap = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 5200 + widget.at * 900),
  );
  late final _go = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    reverseDuration: const Duration(milliseconds: 420),
  );
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (stillness(context)) {
      _open.value = 1;
      _lap.stop();
    } else {
      _open.forward();
      _lap.repeat();
    }
  }

  @override
  void dispose() {
    _open.dispose();
    _lap.dispose();
    _go.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_busy) return;
    _busy = true;
    HapticFeedback.lightImpact();
    if (!stillness(context)) await _go.forward();
    if (mounted) await widget.onTap();
    _busy = false;
    if (mounted) await _go.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final start = 62.0 + widget.at * 20;
    return Semantics(
      button: true,
      label: '${widget.title}. ${widget.text}',
      excludeSemantics: true,
      onTap: _run,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _run,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 112),
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _LanePainter(
                at: widget.at,
                start: start,
                open: _open,
                lap: _lap,
                go: _go,
              ),
              child: AnimatedBuilder(
                animation: _open,
                builder: (_, child) {
                  final t = const Interval(
                    .3,
                    1,
                    curve: Curves.easeOutCubic,
                  ).transform(_open.value);
                  return Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(-36 * (1 - t), 0),
                      child: child,
                    ),
                  );
                },
                child: Padding(
                  padding: EdgeInsets.fromLTRB(start + 22, 16, 20, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.title.toUpperCase(),
                                textScaler: TextScaler.noScaling,
                                style: score(
                                  widget.at == 0 ? 50 : 42,
                                  Colors.white,
                                  tracking: .025,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.text,
                              style: tx(
                                14.5,
                                Colors.white.withValues(alpha: .72),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 24,
                        color: Colors.white.withValues(alpha: .8),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanePainter extends CustomPainter {
  _LanePainter({
    required this.at,
    required this.start,
    required this.open,
    required this.lap,
    required this.go,
  }) : super(repaint: Listenable.merge([open, lap, go]));

  final int at;

  /// How far along this lane's start line is painted.
  final double start;
  final Animation<double> open;
  final Animation<double> lap;
  final Animation<double> go;

  static const _surface = [
    [Color(0xFF5B52F0), Color(0xFF3B34B4)],
    [Color(0xFF35327F), Color(0xFF262560)],
    [Color(0xFF292856), Color(0xFF1D1D42)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(box)
      ..drawRect(
        box,
        Paint()
          ..shader = LinearGradient(colors: _surface[at]).createShader(box),
      );

    // The tap, sweeping down the lane from its start line.
    if (go.value > 0) {
      final to = start + (size.width - start) * go.value;
      final lit = Rect.fromLTRB(start, 0, to, size.height);
      canvas.drawRect(
        lit,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: .04),
              Colors.white.withValues(alpha: .26),
            ],
          ).createShader(lit),
      );
    }

    final drawn = Curves.easeInOutCubic.transform(open.value);
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: .5)
      ..strokeWidth = 2;
    // Only the lines between lanes, and the two edges of the track.
    void line(double y) =>
        canvas.drawLine(Offset(0, y), Offset(size.width * drawn, y), paint);
    if (at == 0) line(1);
    line(size.height - 1);
    canvas.drawLine(
      Offset(start, 0),
      Offset(start, size.height * drawn),
      paint..strokeWidth = 4,
    );

    // The lane's number, painted on the ground behind the line.
    final number = TextPainter(
      text: TextSpan(
        text: '${at + 1}',
        style: score(56, Colors.white.withValues(alpha: .34 * drawn)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    number.paint(
      canvas,
      Offset(start - 18 - number.width, (size.height - number.height) / 2),
    );
    number.dispose();

    // A runner's light along the line, now and then.
    final t = (lap.value - .25) / .4;
    if (t > 0 && t < 1.4) {
      final x =
          start +
          (size.width - start) *
              Curves.easeIn.transform((t / 1.4).clamp(0, 1)) *
              1.5;
      final y = size.height - 1;
      final tail = Rect.fromLTRB(math.max(start, x - 120), y - 1.5, x, y + 1);
      canvas
        ..drawRect(
          tail,
          Paint()
            ..shader = LinearGradient(
              colors: [Colors.white.withValues(alpha: 0), Colors.white],
            ).createShader(tail),
        )
        ..drawCircle(
          Offset(x, y),
          8,
          Paint()..color = Colors.white.withValues(alpha: .25),
        )
        ..drawCircle(Offset(x, y), 3, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LanePainter old) => old.at != at || old.start != start;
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
