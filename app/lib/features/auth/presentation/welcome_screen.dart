import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/ui/stage.dart';
import '../../../core/widgets/motion.dart' show stillness;
import '../../../core/widgets/shake.dart';
import '../application/auth_providers.dart';
import '../data/session.dart';

/// The front door: the brand, the academy's sign-in, and starting a new one.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    // Night outside, whichever look the app is in.
    value: const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
    child: Scaffold(
      backgroundColor: Stage.page,
      body: Stack(
        children: [
          const Positioned.fill(
            child: Stage(
              radius: 0,
              padding: EdgeInsets.zero,
              centre: Offset(.5, .3),
              lanes: 7,
              child: SizedBox.expand(),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 20),
                        const Center(
                          child: AppLogo(height: 36, ink: Colors.white),
                        ),
                        const Spacer(),
                        const SizedBox(height: 28),
                        const Center(child: _Readiness()),
                        const SizedBox(height: 28),
                        const Spacer(),
                        _In(
                          at: 0,
                          child: Text(
                            'Know when to push\nand when to rest',
                            style: tx(
                              34,
                              Colors.white,
                              weight: bold,
                              tracking: -.035,
                              height: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _In(
                          at: 1,
                          child: Text(
                            'A 30-second check-in each day, and a readiness score your coach can plan around.',
                            style: tx(16, Stage.muted, height: 1.5),
                          ),
                        ),
                        const SizedBox(height: 28),
                        _In(
                          at: 2,
                          child: AppButton(
                            'Sign in to your academy',
                            onTap: () => _open(context, joining: false),
                            fill: Tw.indigo600,
                            wide: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _In(
                          at: 3,
                          child: AppButton(
                            'Set up a new academy',
                            onTap: () => _open(context, joining: true),
                            fill: Colors.white.withValues(alpha: .09),
                            colour: Colors.white,
                            wide: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const _Links(),
                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _open(BuildContext context, {required bool joining}) =>
      showSheet<void>(context, builder: (_) => _Form(joining: joining));
}

/// The score the whole app is about, filling up.
class _Readiness extends StatelessWidget {
  const _Readiness();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 1900),
    curve: const Interval(.12, 1, curve: Curves.easeOutCubic),
    builder: (_, t, _) => Semantics(
      label: 'A sample readiness score',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 214,
        child: CustomPaint(
          painter: DialPainter(
            .87 * t,
            const Color(0xFF34D399),
            Stage.track,
            13,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${(87 * t).round()}', style: score(92, Colors.white)),
                Text(
                  'Ready to train',
                  style: tx(14, Stage.muted, weight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Rises into place, each a beat after the one above it.
class _In extends StatelessWidget {
  const _In({required this.at, required this.child});

  final int at;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: stillness(context) ? 1 : 0, end: 1),
    duration: Duration(milliseconds: 900 + at * 130),
    curve: Interval(.3 + at * .06, 1, curve: Curves.easeOutCubic),
    child: child,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 26 * (1 - t)), child: child),
    ),
  );
}

/// The legal pages open on the website, so there is only ever one version.
class _Links extends StatelessWidget {
  const _Links();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      for (final (label, page) in const [
        ('Terms', 'terms'),
        ('Privacy', 'privacy'),
        ('Refunds', 'refund'),
        ('Contact', 'contact'),
      ])
        Semantics(
          link: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => launchUrl(
              Uri.parse('${AppConfig.siteUrl}/$page'),
              mode: LaunchMode.inAppBrowserView,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Text(label, style: tx(13, Stage.faint)),
            ),
          ),
        ),
    ],
  );
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.joining});

  final bool joining;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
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
      final Session session = _joining
          ? await auth.registerAcademy(
              name: _name.text,
              email: _email.text.toLowerCase(),
              password: _password.text,
              academyType: _gym ? 'gym' : 'sport',
            )
          : await auth.academyLogin(_email.text, _password.text);
      TextInput.finishAutofillContext();
      HapticFeedback.mediumImpact();
      // Closed by hand in between? Then there is nothing left to close.
      if (mounted) navigator.pop();
      await people.signIn(session);
    } on ApiException catch (e) {
      if (mounted) _fail(e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AutofillGroup(
    child: Shake(
      key: _shake,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            _joining ? 'New academy' : 'Welcome back',
            sub: _joining
                ? 'Free for 14 days, no card needed.'
                : "Use your academy's email or its name.",
          ),
          if (_joining) ...[
            GlideBar(
              options: const ['Sport academy', 'Gym'],
              icons: const [Icons.sports_rounded, Icons.fitness_center_rounded],
              picked: _gym ? 1 : 0,
              onPick: (i) => setState(() => _gym = i == 1),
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
          const SizedBox(height: 4),
          AppButton(
            _joining ? 'I already have an academy' : 'Set up a new academy',
            onTap: () => setState(() {
              _joining = !_joining;
              _error = null;
            }),
            colour: Tw.indigo400,
            wide: true,
          ),
        ],
      ),
    ),
  );
}
