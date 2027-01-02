import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/appearance.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../../core/widgets/motion.dart' show PressScale, stillness;
import '../../../core/widgets/shake.dart';
import '../../squad/application/squad_providers.dart';
import '../application/auth_providers.dart';
import '../data/session.dart';
import 'widgets/academy_today.dart';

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
      onRefresh: () async {
        ref
          ..invalidate(rosterProvider)
          ..invalidate(todayProvider);
        await ref.read(todayProvider.future).then((_) {}, onError: (_) {});
      },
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
              picture: _Picture.squad,
              title: me.isGym ? 'Trainer' : 'Coach',
              text: me.isGym ? 'See who is ready' : 'See who is ready',
              onTap: () => open(Session.roleCoach),
            ),
            _Door(
              picture: _Picture.trend,
              title: 'Parent',
              text: 'Follow your child',
              onTap: () => open(Session.roleParent),
            ),
          ],
        ),
        const Gap(12),
        const AcademyToday(),
        const Gap(18),
        AppButton(
          'New here? Create your profile',
          onTap: () => context.push(AppRoutes.join),
          fill: Tw.gray800,
          wide: true,
        ),
        const Gap(12),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          children: [
            QuietButton(
              'Academy and plan',
              onTap: () => context.push(AppRoutes.academy),
            ),
            QuietButton(
              'Switch academy',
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
        padding: EdgeInsets.symmetric(
          horizontal: 22,
          vertical: _tall(context) ? 30 : 22,
        ),
        // The lanes go round the ring.
        centre: const Offset(.79, .5),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    gym ? "I'm a member" : "I'm an athlete",
                    style: tx(
                      26,
                      Colors.white,
                      weight: bold,
                      tracking: -.03,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Check in and see your score',
                    style: tx(15, Stage.muted, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Dial(
              value: 87,
              colour: Stage.risk('green'),
              size: _tall(context) ? 122 : 108,
              stroke: 8,
              track: Stage.track,
              child: Icon(
                gym
                    ? Icons.fitness_center_rounded
                    : Icons.directions_run_rounded,
                size: 40,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Whether the phone is tall enough for the cards to stretch out.
bool _tall(BuildContext context) => MediaQuery.sizeOf(context).height >= 820;

enum _Picture { squad, trend }

class _Door extends StatelessWidget {
  const _Door({
    required this.picture,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final _Picture picture;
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
        SizedBox(
          height: _tall(context) ? 72 : 58,
          width: double.infinity,
          child: _Moving(picture),
        ),
        const SizedBox(height: 20),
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

/// What waits behind a door, as a small chart: the squad's scores for the
/// coach, one athlete's weeks for the parent. It draws itself once, then
/// only just moves.
class _Moving extends StatefulWidget {
  const _Moving(this.picture);

  final _Picture picture;

  @override
  State<_Moving> createState() => _MovingState();
}

class _MovingState extends State<_Moving> with TickerProviderStateMixin {
  late final _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (stillness(context)) {
      _draw.value = 1;
      _idle.stop();
    } else {
      _draw.forward();
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _MovingPainter(widget.picture, _draw, _idle, Tw.gray700),
    ),
  );
}

class _MovingPainter extends CustomPainter {
  _MovingPainter(this.picture, this.draw, this.idle, this.ground)
    : super(repaint: Listenable.merge([draw, idle]));

  final _Picture picture;
  final Animation<double> draw;
  final Animation<double> idle;
  final Color ground;

  static const _squad = [.82, .64, .93, .38, .74, .88, .58];
  static const _weeks = [.34, .46, .4, .58, .52, .7, .86];

  @override
  void paint(Canvas canvas, Size size) =>
      picture == _Picture.squad ? _bars(canvas, size) : _line(canvas, size);

  void _bars(Canvas canvas, Size size) {
    const wide = 8.0;
    final step = (size.width - wide) / (_squad.length - 1);
    for (final (i, v) in _squad.indexed) {
      final t = Interval(
        i * .07,
        .55 + i * .07,
        curve: Curves.easeOutCubic,
      ).transform(draw.value);
      final sway = math.sin((idle.value + i / _squad.length) * 2 * math.pi);
      final tall = math.max(wide, size.height * (v + .04 * sway) * t);
      RRect bar(double h) => RRect.fromRectAndRadius(
        Rect.fromLTWH(i * step, size.height - h, wide, h),
        const Radius.circular(wide / 2),
      );
      canvas
        ..drawRRect(bar(size.height), Paint()..color = ground)
        ..drawRRect(
          bar(tall),
          Paint()
            ..color = v >= .7
                ? Tw.emerald500
                : v >= .5
                ? Tw.amber500
                : Tw.rose500,
        );
    }
  }

  void _line(Canvas canvas, Size size) {
    const edge = 7.0;
    Offset at(int i) => Offset(
      (size.width - edge) * i / (_weeks.length - 1),
      edge + (size.height - 2 * edge) * (1 - _weeks[i]),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < _weeks.length; i++) {
      final a = at(i - 1), b = at(i), mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      Paint()
        ..color = ground
        ..strokeWidth = 1.5,
    );
    final m = path.computeMetrics().first;
    final t = Curves.easeInOutCubic.transform(draw.value);
    if (t <= 0) return;
    final shown = m.extractPath(0, m.length * t);
    final head = m.getTangentForOffset(m.length * t)!.position;
    canvas
      ..drawPath(
        Path.from(shown)
          ..lineTo(head.dx, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Tw.indigo500.withValues(alpha: .28),
              Tw.indigo500.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        shown,
        Paint()
          ..color = Tw.indigo500
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    final pulse = (idle.value * 2) % 1;
    canvas
      ..drawCircle(
        head,
        4 + 7 * pulse,
        Paint()..color = Tw.indigo500.withValues(alpha: .35 * (1 - pulse)),
      )
      ..drawCircle(head, 4, Paint()..color = Tw.indigo500);
  }

  @override
  bool shouldRepaint(_MovingPainter old) =>
      old.picture != picture || old.ground != ground;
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
    if (password.isEmpty) {
      return _fail(_parent ? 'Enter the parent code.' : 'Enter your password.');
    }
    final router = GoRouter.of(context);
    final people = ref.read(sessionProvider.notifier);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    if (_coach) {
      try {
        final who = await ref
            .read(authRepositoryProvider)
            .coachLogin(me.academyId, password);
        if (!mounted) return;
        final shown = ref.read(firstCoachPasswordProvider.notifier);
        navigator.pop();
        await shown.used();
        await people.setRole(
          Session.roleCoach,
          coachSport: who.sport,
          firstPassword: who.first,
          pass: who.pass,
        );
        return router.go(AppRoutes.home);
      } on ApiException catch (e) {
        if (!mounted) return;
        return _fail(
          e.statusCode == 401
              ? "That isn't the ${me.staffWord} password. Ask whoever runs the academy."
              : e.isRateLimited
              ? 'Too many tries. Wait a minute and try again.'
              : e.message,
        );
      }
    }
    if (_parent) {
      try {
        final who = await ref
            .read(authRepositoryProvider)
            .parentLogin(me.academyId, name, password);
        if (!mounted) return;
        navigator.pop();
        await people.setRole(
          Session.roleParent,
          athleteName: who.name,
          pass: who.pass,
        );
        return router.go(AppRoutes.home);
      } on ApiException catch (e) {
        if (!mounted) return;
        return _fail(
          e.statusCode == 401
              ? "That name and code don't match. Ask the coach for the code."
              : e.isRateLimited
              ? 'Too many tries. Wait a minute and try again.'
              : e.message,
        );
      }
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
        pass: who.pass,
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
    final first = _coach ? ref.watch(firstCoachPasswordProvider).value : null;
    final (title, sub) = _coach
        ? (gym ? 'Trainer sign-in' : 'Coach sign-in', 'For academy staff only.')
        : _parent
        ? ("Your child's progress", 'The coach can give you the code.')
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
              action: TextInputAction.next,
            ),
          if (!_coach) const SizedBox(height: 16),
          if (_parent)
            AppInput(
              controller: _password,
              label: 'Parent code',
              hint: '6 letters and numbers',
              icon: Icons.key_rounded,
              capitals: TextCapitalization.characters,
              action: TextInputAction.done,
              onSubmitted: (_) => _enter(),
            )
          else
            PasswordInput(
              controller: _password,
              label: 'Password',
              hint: _coach ? 'Staff password' : 'Your password',
              onSubmitted: (_) => _enter(),
            ),
          if (first != null) ...[
            const SizedBox(height: 14),
            AppCard.inset(
              child: Text(
                "Your academy's first ${gym ? 'trainer' : 'coach'} password is $first. You can choose your own once you're in.",
                style: tx(14.5, Tw.gray200, height: 1.5),
              ),
            ),
          ],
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
