import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/web/public_kit.dart';
import '../../../core/web/web_kit.dart';
import '../application/auth_providers.dart';
import '../data/session.dart';
import '../domain/coach_access.dart';

const _line = Color(0x0DFFFFFF); // white at 5%

/// Who is holding the phone: `/login` on the website. The academy is already
/// signed in; this opens the coach, athlete or parent side of it.
class RoleScreen extends ConsumerStatefulWidget {
  const RoleScreen({super.key});

  @override
  ConsumerState<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends ConsumerState<RoleScreen> {
  bool _menu = false;

  void _open(String role) {
    setState(() => _menu = false);
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black.withValues(alpha: .82),
      transitionDuration: const Duration(milliseconds: 300),
      transitionBuilder: (_, t, _, child) {
        final v = CurvedAnimation(parent: t, curve: Curves.ease);
        return FadeTransition(
          opacity: v,
          child: AnimatedBuilder(
            animation: v,
            child: child,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, 10 * (1 - v.value)),
              child: Transform.scale(scale: .95 + .05 * v.value, child: child),
            ),
          ),
        );
      },
      pageBuilder: (_, _, _) => _SignIn(role: role),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final gym = me.isGym;
    return Scaffold(
      backgroundColor: Tw.gray950,
      body: Stack(
        children: [
          const Positioned.fill(child: _Sky()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _nav(me),
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.topCenter,
                  child: _menu
                      ? _dropdown(gym)
                      : const SizedBox(width: double.infinity),
                ),
                Expanded(
                  child: RevealHost(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: const BoxDecoration(
                              border: Border(bottom: BorderSide(color: _line)),
                            ),
                            child: Marquee(
                              const [
                                'Daily Wellness Tracking',
                                'AI Powered Insights',
                                'Injury Prevention',
                                'Match Readiness',
                                'Performance Analytics',
                                'Real-time Monitoring',
                                'Squad Management',
                                'Recovery Optimization',
                              ],
                              dot: Tw.blue500,
                              style: bebas(12, Tw.gray500, tracking: .1),
                            ),
                          ),
                          _hero(gym),
                          _stats(),
                          _features(),
                          _roles(gym),
                          _footer(gym),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nav(Session me) => Container(
    padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: _line)),
    ),
    child: Row(
      children: [
        const WebLogo(height: 32),
        const SizedBox(width: 6),
        Flexible(
          child: _pill(
            '← Switch Academy',
            () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: _pill(
            '🏛️ ${me.academyName.isEmpty ? 'Academy' : me.academyName}',
            () => context.push(AppRoutes.academy),
          ),
        ),
        Semantics(
          container: true,
          button: true,
          label: 'Menu',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _menu = !_menu),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: 22,
                      height: 2,
                      margin: EdgeInsets.only(top: i == 0 ? 0 : 6),
                      decoration: BoxDecoration(
                        color: _menu ? Tw.blue400 : Tw.gray400,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _pill(String label, VoidCallback onTap) => Semantics(
    container: true,
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Tw.gray800),
        ),
        child: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: dm(12, Tw.gray500, height: 1.25),
        ),
      ),
    ),
  );

  Widget _dropdown(bool gym) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    decoration: const BoxDecoration(
      color: Tw.gray950,
      border: Border(bottom: BorderSide(color: _line)),
    ),
    child: Column(
      children: [
        PublicButton(
          gym ? '🏋️‍♂️ Trainer Login' : '🧑‍💼 Coach Login',
          onTap: () => _open(Session.roleCoach),
          fill: Tw.blue600,
          radius: 12,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        const SizedBox(height: 12),
        _outline(
          gym ? '🏋️ Member Portal' : '🏃 Athlete Portal',
          Session.roleAthlete,
        ),
        if (!gym) ...[
          const SizedBox(height: 12),
          _outline('👨‍👩‍👧 Parent View', Session.roleParent),
        ],
      ],
    ),
  );

  Widget _outline(String label, String role) => PublicButton(
    label,
    onTap: () => _open(role),
    border: Colors.white.withValues(alpha: .1),
    colour: Tw.gray300,
    weight: FontWeight.w400,
    radius: 12,
    wide: true,
    padding: const EdgeInsets.symmetric(vertical: 12),
  );

  Widget _hero(bool gym) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 80, 20, 48),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FadeUp(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Tw.blue500.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: Tw.blue500.withValues(alpha: .2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _Pulse(Tw.blue400),
                const SizedBox(width: 8),
                Text(
                  'AI SPORTS PERFORMANCE PLATFORM',
                  style: dm(12, Tw.blue400, weight: semibold, tracking: .08),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
        FadeUp(child: Text('TRAIN', style: bebas(72, Colors.white))),
        ShimmerText(
          'SMARTER.',
          style: bebas(72, Colors.white),
          colours: const [
            Tw.blue400,
            Color(0xFFA78BFA),
            Tw.emerald400,
            Tw.blue400,
          ],
        ),
        FadeUp(child: Text('WIN MORE.', style: bebas(72, Colors.white))),
        const SizedBox(height: 24),
        FadeUp(
          delay: 200,
          child: Text(
            gym
                ? "The AI-powered wellness platform built for serious trainers. Track your members' readiness in real-time and get actionable insights before every session."
                : "The AI-powered wellness platform built for serious coaches. Track your squad's readiness in real-time and get actionable insights before every session.",
            style: dm(18, Tw.gray400, weight: FontWeight.w300, height: 1.625),
          ),
        ),
        const SizedBox(height: 40),
        FadeUp(
          delay: 400,
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              PublicButton(
                gym ? 'Start as Trainer →' : 'Start as Coach →',
                onTap: () => _open(Session.roleCoach),
                fill: Tw.blue600,
              ),
              PublicButton(
                gym ? 'Member Check-in ↗' : 'Athlete Check-in ↗',
                onTap: () => _open(Session.roleAthlete),
                border: Colors.white.withValues(alpha: .1),
                colour: Tw.gray300,
                weight: FontWeight.w400,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _stats() => FadeUp(
    delay: 600,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
      margin: const EdgeInsets.only(bottom: 80),
      decoration: const BoxDecoration(
        border: Border.symmetric(horizontal: BorderSide(color: _line)),
      ),
      child: PairGrid(
        gap: 24,
        children: [
          for (final (v, label, colour) in const [
            ('2x', 'Faster Recovery', Tw.blue400),
            ('98%', 'Check-in Rate', Tw.green400),
            ('AI', 'Daily Insights', Tw.purple400),
            ('0', 'Preventable Injuries', Tw.yellow400),
          ])
            Column(
              children: [
                Text(v, style: bebas(36, colour, height: 1.11)),
                const SizedBox(height: 8),
                Text(
                  label.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: dm(12, Tw.gray500, tracking: .1, height: 1.33),
                ),
              ],
            ),
        ],
      ),
    ),
  );

  Widget _features() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 76),
    child: Column(
      children: [
        Reveal(
          child: Column(
            children: [
              Text(
                'PLATFORM FEATURES',
                style: dm(12, Tw.blue400, tracking: .1),
              ),
              const SizedBox(height: 12),
              Text(
                'BUILT FOR CHAMPIONS',
                textAlign: TextAlign.center,
                style: bebas(36, Colors.white, height: 1.11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),
        for (final (icon, title, text) in const [
          (
            '📊',
            'REAL-TIME DASHBOARD',
            "See every athlete's wellness the moment they check in. Energy, sleep, soreness — all in one view.",
          ),
          (
            '🤖',
            'AI COACHING INSIGHTS',
            "AI analyzes your squad and tells you who needs rest and who's ready to go hard.",
          ),
          (
            '⚡',
            '30-SECOND CHECK-IN',
            'Athletes submit wellness data in under a minute. Simple sliders, zero friction.',
          ),
          (
            '🚨',
            'INJURY RISK ALERTS',
            'Get flagged automatically when an athlete shows signs of overtraining.',
          ),
          (
            '📈',
            'PERFORMANCE TRENDS',
            'Track wellness across weeks and months to optimize your training cycles.',
          ),
          (
            '👨‍👩‍👧',
            'PARENT VISIBILITY',
            "Parents get a read-only view of their child's wellness and AI coach messages.",
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Reveal(
              child: WebCard(
                colour: Tw.gray900,
                border: _line,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(icon, style: tx(24, Colors.white)),
                    const SizedBox(height: 16),
                    Text(title, style: bebas(18, Colors.white, height: 1.55)),
                    const SizedBox(height: 12),
                    Text(
                      text,
                      style: dm(
                        14,
                        Tw.gray500,
                        weight: FontWeight.w300,
                        height: 1.625,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _roles(bool gym) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
    child: Column(
      children: [
        _roleCard(
          role: Session.roleCoach,
          colour: Tw.blue500,
          deep: const Color(0x80172554),
          icon: gym ? '🏋️‍♂️' : '🧑‍💼',
          title: gym ? 'FOR TRAINERS' : 'FOR COACHES',
          text: gym
              ? 'Track all your gym members. Log their sessions, view recovery, and get AI workout recommendations.'
              : 'Track your entire squad. Get AI-powered recommendations before every session and match day.',
          points: gym
              ? const [
                  'Real-time member dashboard',
                  'Log sessions per member',
                  'AI workout planning',
                ]
              : const [
                  'Real-time athlete dashboard',
                  'AI insights and injury alerts',
                  'Match readiness overview',
                ],
          button: gym ? 'Trainer Login →' : 'Login as Coach →',
          fill: Tw.blue600,
        ),
        const SizedBox(height: 24),
        _roleCard(
          role: Session.roleAthlete,
          colour: Tw.green500,
          deep: const Color(0x80052E16),
          icon: gym ? '🏋️' : '🏃',
          title: gym ? 'FOR MEMBERS' : 'FOR ATHLETES',
          text: gym
              ? 'Log your daily recovery, muscle groups trained, and workout type in under a minute.'
              : 'Check in daily in 30 seconds. Let your coach know how your body feels every day.',
          points: gym
              ? const [
                  'Daily recovery check-in',
                  'Log muscle groups & workout type',
                  'Personal readiness score',
                ]
              : const [
                  '30 second daily check-in',
                  'Track your own wellness trends',
                  'Personal readiness score',
                ],
          button: gym ? 'Member Check-in →' : 'Athlete Check-in →',
          fill: Tw.green600,
        ),
        if (!gym) ...[
          const SizedBox(height: 24),
          _roleCard(
            role: Session.roleParent,
            colour: Tw.purple500,
            deep: const Color(0x803B0764),
            icon: '👨‍👩‍👧',
            title: 'FOR PARENTS',
            text: "Stay informed about your child's training wellness and get the AI coach's message for them.",
            points: const [
              '7-day wellness trend chart',
              'AI readiness score',
              'Coach AI message for your child',
            ],
            button: 'Parent View →',
            fill: Tw.purple600,
          ),
        ],
      ],
    ),
  );

  Widget _roleCard({
    required String role,
    required Color colour,
    required Color deep,
    required String icon,
    required String title,
    required String text,
    required List<String> points,
    required String button,
    required Color fill,
  }) => Reveal(
    child: GestureDetector(
      onTap: () => _open(role),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colour.withValues(alpha: .2)),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [deep, Tw.gray900],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(icon, style: tx(36, Colors.white)),
            const SizedBox(height: 20),
            Text(title, style: bebas(24, Colors.white, height: 1.33)),
            const SizedBox(height: 12),
            Text(
              text,
              style: dm(14, Tw.gray400, weight: FontWeight.w300, height: 1.625),
            ),
            const SizedBox(height: 12),
            for (final p in points)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text.rich(
                  TextSpan(
                    text: '→  ',
                    style: dm(14, colour),
                    children: [TextSpan(text: p, style: dm(14, Tw.gray300))],
                  ),
                ),
              ),
            const SizedBox(height: 24),
            PublicButton(
              button,
              onTap: () => _open(role),
              fill: fill,
              radius: 12,
              wide: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _footer(bool gym) => Container(
    padding: EdgeInsets.fromLTRB(
      20,
      32,
      20,
      32 + MediaQuery.viewPaddingOf(context).bottom,
    ),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: _line)),
    ),
    child: Column(
      children: [
        const Opacity(opacity: .5, child: WebLogo(height: 32)),
        const SizedBox(height: 8),
        Text(
          'Built for serious ${gym ? 'trainers and members' : 'coaches and athletes'} · © 2026',
          textAlign: TextAlign.center,
          style: dm(12, Tw.gray500),
        ),
      ],
    ),
  );
}

/// The small dot beside a live label.
class _Pulse extends StatelessWidget {
  const _Pulse(this.colour);

  final Color colour;

  @override
  Widget build(BuildContext context) => Drift(
    child: Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
    ),
    builder: (_, t, child) =>
        Opacity(opacity: .75 + .25 * math.cos(t * math.pi), child: child),
  );
}

/// Two soft lights, five faint lines and a drift of blue dust.
class _Sky extends StatelessWidget {
  const _Sky();

  static final _dust = List.generate(20, (i) {
    final r = math.Random(i * 7 + 3);
    return (
      x: r.nextDouble(),
      y: r.nextDouble(),
      size: r.nextDouble() * 3 + 1,
      time: r.nextDouble() * 10 + 8,
      delay: r.nextDouble() * 5,
    );
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: Drift(
        builder: (_, t, _) =>
            CustomPaint(painter: _SkyPainter(t), size: Size.infinite),
      ),
    ),
  );
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    void orb(Offset at, double r, Color c) => canvas.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [c, c.withValues(alpha: 0)],
          stops: const [0, .7],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
    double bob(double period) => -10 + 10 * math.cos(t / period * math.pi * 2);
    orb(
      Offset(size.width - 200, 100 + bob(12)),
      300,
      Tw.blue500.withValues(alpha: .08),
    );
    orb(
      Offset(100, size.height - 100 + bob(15)),
      200,
      Tw.emerald400.withValues(alpha: .06),
    );
    for (final x in const [.15, .30, .45, .60, .75]) {
      canvas.drawRect(
        Rect.fromLTWH(size.width * x, 0, 1, size.height),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: .05),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
    }
    for (final d in _Sky._dust) {
      final p = ((t - d.delay) / d.time) % 1;
      if (t < d.delay) continue;
      final seen = p < .1
          ? p / .1
          : p > .9
          ? (1 - p) / .1
          : 1.0;
      canvas.drawCircle(
        Offset(size.width * d.x + 20 * p, size.height * d.y - 100 * p),
        d.size / 2,
        Paint()..color = Tw.blue500.withValues(alpha: .4 * seen),
      );
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.t != t;
}

/// The sign-in box for one of the three sides.
class _SignIn extends ConsumerStatefulWidget {
  const _SignIn({required this.role});

  final String role;

  @override
  ConsumerState<_SignIn> createState() => _SignInState();
}

class _SignInState extends ConsumerState<_SignIn> {
  final _text = TextEditingController();
  String? _error;
  bool _busy = false;

  bool get _coach => widget.role == Session.roleCoach;
  bool get _parent => widget.role == Session.roleParent;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    final me = ref.read(sessionProvider);
    final typed = _text.text.trim();
    if (me == null || _busy) return;
    if (typed.isEmpty) {
      setState(
        () => _error = _parent
            ? "Please enter your child's name."
            : 'Please enter your password.',
      );
      return;
    }
    final router = GoRouter.of(context);
    final people = ref.read(sessionProvider.notifier);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_coach) {
        final access = CoachAccess.of(typed);
        if (access == null) {
          throw ApiException(
            'Wrong password. Ask your academy for the ${me.staffWord} password.',
          );
        }
        navigator.pop();
        await people.setRole(Session.roleCoach, coachSport: access.sport);
        router.go(AppRoutes.home);
      } else if (_parent) {
        navigator.pop();
        await people.setRole(Session.roleParent, athleteName: typed);
        router.go(AppRoutes.home);
      } else {
        final who = await ref
            .read(authRepositoryProvider)
            .athleteLogin(password: typed, academyId: me.academyId);
        navigator.pop();
        await people.setRole(
          Session.roleAthlete,
          athleteName: who.name,
          sport: who.sport,
        );
        router.go(AppRoutes.home);
        // The day's check-in comes first, with the dashboard behind it.
        if (!me.isGym) router.push(AppRoutes.checkIn);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.statusCode == 401
            ? 'Invalid password. Use firstname + last initial + 123 (e.g. jineshn123)'
            : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final gym = ref.watch(sessionProvider)?.isGym ?? false;
    final (over, title, button, fill) = switch (widget.role) {
      Session.roleCoach => (
        gym ? 'Trainer Portal' : 'Coach Portal',
        'WELCOME BACK',
        'Access Dashboard →',
        Tw.blue600,
      ),
      Session.roleParent => (
        'Parent View',
        'VIEW PROGRESS',
        'View My Child →',
        Tw.purple600,
      ),
      _ => (
        gym ? 'Member Portal' : 'Athlete Portal',
        gym ? 'LOG IN' : 'CHECK IN',
        gym ? 'Enter as Member →' : 'Submit Check-in →',
        Tw.green600,
      ),
    };
    return SafeArea(
      child: Padding(
        padding: MediaQuery.viewInsetsOf(context) + const EdgeInsets.all(16),
        child: Center(
          child: Material(
            color: Tw.gray950,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Colors.white.withValues(alpha: .1)),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                over.toUpperCase(),
                                style: dm(12, Tw.gray500, tracking: .1),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                title,
                                style: bebas(28, Colors.white, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: Tw.gray800,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: CloseX(
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    Text(
                      _parent ? "CHILD'S NAME" : 'PASSWORD',
                      style: dm(12, Tw.gray500, tracking: .1),
                    ),
                    const SizedBox(height: 12),
                    PublicInput(
                      controller: _text,
                      hint: _parent ? 'Full name' : 'Enter password',
                      obscure: !_parent,
                      autofocus: true,
                      focus: _parent ? Tw.purple500 : Tw.blue500,
                      capitals: _parent
                          ? TextCapitalization.words
                          : TextCapitalization.none,
                      action: TextInputAction.done,
                      onSubmitted: (_) => _enter(),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                    ),
                    const SizedBox(height: 20),
                    if (_error != null) ...[
                      PublicError(_error!),
                      const SizedBox(height: 16),
                    ],
                    PublicButton(
                      _busy ? 'Checking...' : button,
                      onTap: _enter,
                      busy: _busy,
                      fill: fill,
                      wide: true,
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
