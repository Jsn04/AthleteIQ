import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/ui/stage.dart';
import '../../../core/widgets/motion.dart' show PressScale, stillness;
import '../../../core/widgets/shake.dart';
import '../application/auth_providers.dart';
import '../data/session.dart';
import 'welcome_screen.dart' show nightBars;

/// What the app does, for somebody who has never heard of it.
const inOneLine = "See who's ready to train and who needs rest.";

/// The logo, which flies from the welcome page to the sign-in.
const brandTag = 'brand';

Future<void> openSignIn(BuildContext context, {bool joining = false}) =>
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: Duration(
          milliseconds: stillness(context) ? 0 : 520,
        ),
        reverseTransitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, _, _) => SignInScreen(joining: joining),
        transitionsBuilder: (_, t, _, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: t,
            curve: const Interval(0, .5, curve: Curves.easeOut),
          ),
          child: child,
        ),
      ),
    );

/// The academy's own way in: signing in, or starting a new academy.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.joining = false});

  final bool joining;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _shake = GlobalKey<ShakeState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();
  late bool _joining = widget.joining;
  bool _busy = false;
  bool _gym = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _again]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _check() {
    final email = _email.text.trim(), password = _password.text;
    if (!_joining) {
      return email.isEmpty || password.trim().isEmpty
          ? 'Enter your email or academy name, and your password.'
          : null;
    }
    if (_name.text.trim().isEmpty || email.isEmpty || password.trim().isEmpty) {
      return 'Fill in every box.';
    }
    if (password.length < 6) return 'Use at least 6 characters.';
    if (password != _again.text) return 'The two passwords are different.';
    return null;
  }

  void _fail(String text) {
    setState(() {
      _busy = false;
      _error = text;
    });
    _shake.currentState?.shake();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final problem = _check();
    if (problem != null) return _fail(problem);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authRepositoryProvider);
    final people = ref.read(sessionProvider.notifier);
    final navigator = Navigator.of(context);
    try {
      final Session session;
      if (_joining) {
        final made = await auth.registerAcademy(
          name: _name.text,
          email: _email.text.toLowerCase(),
          password: _password.text,
          academyType: _gym ? 'gym' : 'sport',
        );
        session = made.session;
        if (made.coachPassword.isNotEmpty) {
          await FirstCoachPassword.keep(session.academyId, made.coachPassword);
        }
      } else {
        session = await auth.academyLogin(_email.text, _password.text);
      }
      TextInput.finishAutofillContext();
      HapticFeedback.mediumImpact();
      // Closed by hand in between? Then there is nothing left to close.
      if (mounted) navigator.pop();
      await people.signIn(session);
    } on ApiException catch (e) {
      if (mounted) _fail(e.message);
    }
  }

  void _switch(int to) {
    if (_busy || (to == 1) == _joining) return;
    HapticFeedback.selectionClick();
    setState(() {
      _joining = to == 1;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: nightBars,
      child: Scaffold(
        backgroundColor: Stage.page,
        body: Stack(
          children: [
            const Positioned.fill(
              child: Stage(
                radius: 0,
                padding: EdgeInsets.zero,
                centre: Offset(.5, .14),
                lanes: 7,
                child: SizedBox.expand(),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _top(typing),
                  Expanded(
                    child: _Rising(
                      child: Container(
                        width: double.infinity,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: Tw.gray800,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(34),
                          ),
                        ),
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            28,
                            24,
                            24 + MediaQuery.viewPaddingOf(context).bottom,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 460),
                              child: _form(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The brand, which makes way for the keyboard.
  Widget _top(bool typing) => AnimatedContainer(
    duration: Duration(milliseconds: stillness(context) ? 0 : 320),
    curve: Curves.easeOutCubic,
    height: typing ? 64 : 216,
    child: Stack(
      children: [
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: typing ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: const _Heartbeat(),
          ),
        ),
        Positioned.fill(
          child: Padding(
            padding: typing
                ? const EdgeInsets.fromLTRB(64, 11, 64, 11)
                : const EdgeInsets.fromLTRB(64, 22, 64, 48),
            child: Hero(
              tag: brandTag,
              child: FittedBox(
                child: AppLogo(size: 90, ink: Colors.white, stacked: !typing),
              ),
            ),
          ),
        ),
        if (!typing)
          Positioned(
            left: 24,
            right: 24,
            bottom: 18,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(inOneLine, style: tx(15, Stage.muted, height: 1.2)),
            ),
          ),
        Positioned(
          left: 12,
          top: 8,
          child: Semantics(
            button: true,
            label: 'Back',
            child: IconButton(
              onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: .1),
                fixedSize: const Size.square(44),
              ),
              icon: const Icon(
                Icons.arrow_back_rounded,
                size: 22,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _form() => AutofillGroup(
    child: Shake(
      key: _shake,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: stillness(context) ? 0 : 320),
              layoutBuilder: (now, before) => Stack(
                alignment: Alignment.centerLeft,
                children: [...before, ?now],
              ),
              child: Text(
                _joining ? 'GET STARTED' : 'SIGN IN',
                key: ValueKey(_joining),
                semanticsLabel: _joining ? 'Get started' : 'Sign in',
                textScaler: TextScaler.noScaling,
                style: score(46, Tw.ink, tracking: .02),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _joining
                ? 'Free for 14 days, no card needed.'
                : "Use your academy's email or its name.",
            style: tx(15, Tw.gray400, height: 1.45),
          ),
          const SizedBox(height: 20),
          GlideBar(
            options: const ['Sign in', 'New academy'],
            picked: _joining ? 1 : 0,
            onPick: _switch,
          ),
          const SizedBox(height: 22),
          if (_joining) ...[
            Row(
              children: [
                for (final (i, name, icon) in const [
                  (0, 'Sport academy', Icons.sports_rounded),
                  (1, 'Gym', Icons.fitness_center_rounded),
                ]) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: _Kind(
                      name,
                      icon: icon,
                      on: _gym == (i == 1),
                      onTap: () => setState(() => _gym = i == 1),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 18),
            AppInput(
              controller: _name,
              label: _gym ? 'Gym name' : 'Academy name',
              hint: 'As your members know it',
              icon: Icons.apartment_rounded,
              capitals: TextCapitalization.words,
              action: TextInputAction.next,
            ),
            const SizedBox(height: 16),
          ],
          AppInput(
            controller: _email,
            // Signing in takes either, as on the website.
            label: _joining ? 'Email' : 'Email or academy name',
            hint: _joining ? 'name@example.com' : 'Email or your academy name',
            icon: _joining
                ? Icons.mail_outline_rounded
                : Icons.apartment_rounded,
            keyboard: _joining
                ? TextInputType.emailAddress
                : TextInputType.text,
            action: TextInputAction.next,
            autofill: [
              if (!_joining) AutofillHints.username,
              AutofillHints.email,
            ],
          ),
          const SizedBox(height: 16),
          PasswordInput(
            controller: _password,
            label: 'Password',
            hint: _joining ? 'At least 6 characters' : 'Your academy password',
            autofill: [
              _joining ? AutofillHints.newPassword : AutofillHints.password,
            ],
            onSubmitted: _joining ? null : (_) => _submit(),
          ),
          if (_joining) ...[
            const SizedBox(height: 16),
            PasswordInput(
              controller: _again,
              label: 'Password again',
              hint: 'The same password',
              onSubmitted: (_) => _submit(),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            FormError(_error!),
          ],
          const SizedBox(height: 22),
          AppButton(
            _busy
                ? (_joining ? 'Setting up' : 'Signing in')
                : _joining
                ? 'Create academy'
                : 'Sign in',
            onTap: _submit,
            busy: _busy,
            fill: Tw.indigo600,
            wide: true,
          ),
        ],
      ),
    ),
  );
}

/// Comes up from the bottom with the page, and goes back down with it.
class _Rising extends StatelessWidget {
  const _Rising({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final page = ModalRoute.of(context)?.animation;
    if (page == null) return child;
    return SlideTransition(
      position: Tween(begin: const Offset(0, .5), end: Offset.zero).animate(
        CurvedAnimation(
          parent: page,
          curve: const Cubic(.2, .9, .25, 1),
          reverseCurve: Curves.easeInCubic,
        ),
      ),
      child: child,
    );
  }
}

/// Which kind of academy is being set up.
class _Kind extends StatelessWidget {
  const _Kind(
    this.name, {
    required this.icon,
    required this.on,
    required this.onTap,
  });

  final String name;
  final IconData icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: PressScale(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: on ? Tw.indigo500.withValues(alpha: .14) : Tw.gray850,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: on ? Tw.indigo500 : Colors.transparent,
              width: 1.6,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 24, color: on ? Tw.indigo400 : Tw.gray500),
              const SizedBox(height: 10),
              Text(
                name,
                style: tx(
                  14.5,
                  on ? Tw.ink : Tw.gray400,
                  weight: semibold,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The logo's own line, running in from the edge of the screen, through the
/// mark and out the other side. The mark answers with a ripple.
class _Heartbeat extends StatefulWidget {
  const _Heartbeat();

  @override
  State<_Heartbeat> createState() => _HeartbeatState();
}

class _HeartbeatState extends State<_Heartbeat>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (stillness(context)) {
      _c
        ..stop()
        ..value = 0;
    } else {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _HeartbeatPainter(_c)));
}

class _HeartbeatPainter extends CustomPainter {
  _HeartbeatPainter(this.time) : super(repaint: time);

  final Animation<double> time;

  /// Where the middle of the mark sits in the header, and its radius.
  static const _middle = 59.0, _mark = 37.0;

  static const _beat = [
    (-.5, 0.0),
    (-.24, 0.0),
    (-.12, -22.0),
    (.02, 20.0),
    (.14, -14.0),
    (.24, 0.0),
    (.5, 0.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, _middle);
    for (final at in const [.17, .83]) {
      for (final (x, y) in _beat) {
        path.lineTo(size.width * at + x * 74, _middle + y);
      }
    }
    path.lineTo(size.width, _middle);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2;
    canvas.drawPath(path, stroke..color = Colors.white.withValues(alpha: .09));
    final t = time.value;
    if (t == 0) return;

    final m = path.computeMetrics().first;
    // Runs past the end, so the tail leaves the screen too.
    const tail = .3;
    final head = t * (1 + tail);
    const steps = 18;
    for (var i = 0; i < steps; i++) {
      final a = head - tail * (1 - i / steps);
      final b = a + tail / steps;
      if (b <= 0 || a >= 1) continue;
      canvas.drawPath(
        m.extractPath(math.max(a, 0) * m.length, math.min(b, 1) * m.length),
        stroke
          ..strokeWidth = 2.4
          ..color = Color.lerp(
            const Color(0xFF818CF8),
            const Color(0xFF34D399),
            i / steps,
          )!.withValues(alpha: i / steps),
      );
    }
    final tip = head < 1 ? m.getTangentForOffset(head * m.length) : null;
    if (tip != null) {
      canvas
        ..drawCircle(
          tip.position,
          7,
          Paint()..color = const Color(0xFF34D399).withValues(alpha: .25),
        )
        ..drawCircle(tip.position, 2.6, Paint()..color = Colors.white);
    }

    final since = (head - .5) / .5;
    if (since > 0 && since < 1) {
      for (final late in const [0.0, .22]) {
        final r = (since - late) / (1 - late);
        if (r <= 0) continue;
        canvas.drawCircle(
          Offset(size.width / 2, _middle),
          _mark + 34 * Curves.easeOut.transform(r),
          stroke
            ..strokeWidth = 1.5
            ..color = const Color(0xFF818CF8).withValues(alpha: .5 * (1 - r)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HeartbeatPainter old) => false;
}
