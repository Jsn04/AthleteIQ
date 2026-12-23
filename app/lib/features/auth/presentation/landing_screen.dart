import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/web/public_kit.dart';
import '../../../core/web/web_kit.dart';
import '../../../core/widgets/motion.dart' show stillness;
import '../application/auth_providers.dart';
import '../data/session.dart';
import 'widgets/product_story.dart';

const _line = Color(0x0DFFFFFF); // white at 5%
const _panel = Color(0x05FFFFFF); // white at 2%
const _violet = Color(0xFFA78BFA);

const landingShimmer = [Tw.indigo500, _violet, Tw.blue400, Tw.indigo500];
const indigoButton = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Tw.indigo500, Tw.indigo600],
);

/// The front door: `/` on the website. What AthleteIQ is, and the academy's
/// own sign-in and sign-up.
class LandingScreen extends ConsumerStatefulWidget {
  const LandingScreen({super.key});

  @override
  ConsumerState<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends ConsumerState<LandingScreen> {
  final _scroll = ScrollController();
  final _formKey = GlobalKey();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _joining = false;
  bool _busy = false;
  String _type = 'sport';
  String? _error;
  String? _done;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _again]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _tab(bool joining) {
    FocusScope.of(context).unfocus();
    setState(() {
      _joining = joining;
      _error = _done = null;
      _type = 'sport';
      for (final c in [_name, _email, _password, _again]) {
        c.clear();
      }
    });
  }

  /// The button at the foot of the page: open the sign-up tab and bring the
  /// form back into view.
  void _startSignup() {
    _tab(true);
    final form = _formKey.currentContext;
    if (form == null) return;
    Scrollable.ensureVisible(
      form,
      duration: Duration(milliseconds: stillness(context) ? 0 : 700),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _submit() async {
    if (_busy) return;
    final problem = _check();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authRepositoryProvider);
    final people = ref.read(sessionProvider.notifier);
    try {
      final Session session;
      if (_joining) {
        session = await auth.registerAcademy(
          name: _name.text,
          email: _email.text.toLowerCase(),
          password: _password.text,
          academyType: _type,
        );
        if (!mounted) return;
        setState(
          () => _done =
              'Academy "${_name.text.trim()}" created! Signing you in...',
        );
        await Future<void>.delayed(const Duration(milliseconds: 1200));
      } else {
        session = await auth.academyLogin(_email.text, _password.text);
      }
      TextInput.finishAutofillContext();
      await people.signIn(session);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  String? _check() {
    final email = _email.text.trim(), password = _password.text;
    if (!_joining) {
      return email.isEmpty || password.trim().isEmpty
          ? 'Email and password are required.'
          : null;
    }
    if (_name.text.trim().isEmpty || email.isEmpty || password.trim().isEmpty) {
      return 'All fields are required.';
    }
    if (password != _again.text) return 'Passwords do not match.';
    if (password.length < 6) return 'Password must be at least 6 characters.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final counts = ref.watch(platformCountsProvider).value;
    final online = ref.watch(backendHealthProvider);
    return Scaffold(
      backgroundColor: Tw.gray950,
      body: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          SafeArea(
            bottom: false,
            child: RevealHost(
              child: SingleChildScrollView(
                controller: _scroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _nav(online.value),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: _line)),
                      ),
                      child: Marquee(
                        const [
                          'Workload Management',
                          'Injury Signals',
                          'Session Logging',
                          'Readiness Scores',
                          'Parent Insights',
                          'Squad Analytics',
                          'ACWR Tracking',
                          'Mental Performance',
                          'Drill Planning',
                          'Deception Detection',
                        ],
                        seconds: 32,
                        gap: 40,
                        dot: Tw.indigo500.withValues(alpha: .5),
                        style: dm(
                          11,
                          Tw.gray700,
                          weight: semibold,
                          tracking: .18,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 40, 16, 40),
                      child: Column(
                        children: [
                          _hero(),
                          const SizedBox(height: 48),
                          KeyedSubtree(key: _formKey, child: _form()),
                          const SizedBox(height: 24),
                          _links(),
                        ],
                      ),
                    ),
                    ProductStory(counts: counts, onStart: _startSignup),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.viewPaddingOf(context).top,
            left: 0,
            right: 0,
            child: _Progress(_scroll),
          ),
        ],
      ),
    );
  }

  /// "Online" is asked, not assumed. Until the answer is in, it says so.
  Widget _nav(bool? online) {
    final (label, colour) = switch (online) {
      true => ('Online', Tw.green400),
      false => ('Waking up', Tw.amber400),
      null => ('Connecting', Tw.gray400),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Tw.indigo500,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Tw.indigo500.withValues(alpha: .3),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Text('⚡', style: tx(14, Colors.white, weight: black)),
          ),
          const SizedBox(width: 12),
          Text('ATHLETEIQ', style: bebas(20, Colors.white, height: 1.4)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: colour.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: colour.withValues(alpha: .2)),
            ),
            child: Row(
              children: [
                _LiveDot(colour),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: dm(12, colour, weight: semibold, height: 1.33),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero() => Column(
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Tw.indigo500.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Tw.indigo500.withValues(alpha: .25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Tw.indigo400,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'PERFORMANCE INTELLIGENCE',
              style: dm(11, Tw.indigo400, weight: bold, tracking: .1),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            Text('KNOW EVERY ', style: bebas(48, Colors.white)),
            ShimmerText(
              'ATHLETE.',
              seconds: 3,
              colours: landingShimmer,
              style: bebas(48, Colors.white),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Full squad wellness, workload data, and injury signals — in one place.',
        textAlign: TextAlign.center,
        style: dm(14, Tw.gray500, weight: FontWeight.w300, height: 1.43),
      ),
      const SizedBox(height: 16),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Row(
          children: [
            for (final (i, (v, label, colour)) in const [
              ('3 MIN', 'Squad Log', Tw.indigo400),
              ('15+', 'Sports', Tw.blue400),
              ('100', 'Readiness', Tw.green400),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _panel,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _line),
                  ),
                  child: Column(
                    children: [
                      Text(v, style: bebas(24, colour, height: 1.33)),
                      FittedBox(
                        child: Text(
                          label.toUpperCase(),
                          style: dm(
                            10,
                            Tw.gray500,
                            weight: semibold,
                            tracking: .1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );

  // ── the form ──────────────────────────────────────────────────────────

  Widget _form() => Container(
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: .07)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ACADEMY PORTAL',
                style: dm(11, Tw.gray500, weight: bold, tracking: .2),
              ),
              const SizedBox(height: 4),
              Text(
                _joining ? 'GET STARTED' : 'SIGN IN',
                style: bebas(30, Colors.white, height: 1.2),
              ),
              const SizedBox(height: 4),
              Text(
                _joining
                    ? 'Set up your academy in under 2 minutes.'
                    : 'Enter your credentials to access your dashboard.',
                style: dm(14, Tw.gray500),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: _line),
        Row(
          children: [
            _tabButton('Sign In', false),
            _tabButton('New Academy', true),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: AutofillGroup(
            child: AnimatedSize(
              duration: Duration(milliseconds: stillness(context) ? 0 : 220),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_joining) ...[
                    _field(
                      'Academy Name',
                      _name,
                      'e.g. Mumbai Athletic Club',
                      capitals: TextCapitalization.words,
                    ),
                    _typePicker(),
                  ],
                  _field(
                    _joining ? 'Email' : 'Email or Academy Name',
                    _email,
                    _joining
                        ? 'coach@youracademy.com'
                        : 'Email or your academy name',
                    keyboard: TextInputType.emailAddress,
                    autofill: const [AutofillHints.username],
                  ),
                  _field(
                    'Password',
                    _password,
                    _joining ? 'Min. 6 characters' : '••••••••',
                    secret: true,
                    last: !_joining,
                    autofill: [
                      _joining
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                  ),
                  if (_joining)
                    _field(
                      'Confirm Password',
                      _again,
                      '••••••••',
                      secret: true,
                      last: true,
                    ),
                  if (_error != null) ...[
                    PublicError('—  $_error'),
                    const SizedBox(height: 16),
                  ],
                  if (_done != null) ...[
                    PublicError('✓  $_done', colour: Tw.green400),
                    const SizedBox(height: 16),
                  ],
                  PublicButton(
                    _busy
                        ? (_joining ? 'CREATING...' : 'SIGNING IN...')
                        : (_joining ? 'CREATE ACADEMY →' : 'SIGN IN →'),
                    onTap: _submit,
                    busy: _busy,
                    gradient: indigoButton,
                    weight: black,
                    tracking: .1,
                    radius: 12,
                    wide: true,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  const SizedBox(height: 4),
                  Semantics(
                    container: true,
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _tab(!_joining),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
                        child: Text.rich(
                          TextSpan(
                            text: _joining
                                ? 'Already registered? '
                                : 'No academy yet? ',
                            children: [
                              TextSpan(
                                text: _joining ? 'Sign in' : 'Register here',
                                style: dm(12, Tw.indigo400, weight: bold),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: dm(12, Tw.gray500),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _included(),
      ],
    ),
  );

  Widget _tabButton(String label, bool joining) {
    final on = _joining == joining;
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? null : () => _tab(joining),
          child: Container(
            height: 47,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? Tw.indigo500.withValues(alpha: .05) : null,
              border: Border(
                bottom: BorderSide(
                  color: on ? Tw.indigo500 : _line,
                  width: on ? 2 : 1,
                ),
              ),
            ),
            child: Text(
              label.toUpperCase(),
              style: dm(
                12,
                on ? Tw.indigo400 : Tw.gray500,
                weight: bold,
                tracking: .1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController text,
    String hint, {
    bool secret = false,
    bool last = false,
    TextInputType? keyboard,
    TextCapitalization capitals = TextCapitalization.none,
    Iterable<String>? autofill,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: dm(11, Tw.gray500, weight: bold, tracking: .1),
        ),
        const SizedBox(height: 8),
        PublicInput(
          controller: text,
          hint: hint,
          obscure: secret,
          keyboard: keyboard,
          capitals: capitals,
          autofill: autofill,
          focus: Tw.indigo500,
          fill: const Color(0x08FFFFFF),
          radius: 12,
          pad: 13,
          action: last ? TextInputAction.done : TextInputAction.next,
          onSubmitted: last ? (_) => _submit() : null,
        ),
      ],
    ),
  );

  Widget _typePicker() => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ACADEMY TYPE',
          style: dm(11, Tw.gray500, weight: bold, tracking: .1),
        ),
        const SizedBox(height: 8),
        PairGrid(
          gap: 8,
          children: [
            for (final (value, label, icon, text) in const [
              ('sport', 'Sport Academy', '⚡', 'Team sports, ACWR, injury risk'),
              (
                'gym',
                'Gym / Fitness',
                '🏋️',
                'Muscle tracking, workout logging',
              ),
            ])
              Semantics(
                container: true,
                button: true,
                selected: _type == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _type = value),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _type == value
                          ? Tw.indigo500.withValues(alpha: .1)
                          : _panel,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _type == value
                            ? Tw.indigo500.withValues(alpha: .6)
                            : Colors.white.withValues(alpha: .08),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(icon, style: tx(16, Colors.white)),
                        const SizedBox(height: 4),
                        Text(
                          label.toUpperCase(),
                          style: dm(
                            12,
                            _type == value ? Tw.indigo300 : Tw.gray400,
                            weight: black,
                            tracking: .05,
                            height: 1.33,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(text, style: dm(10, Tw.gray500, height: 1.25)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _included() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
    child: Column(
      children: [
        Row(
          children: [
            const Expanded(child: Divider(color: _line)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                "WHAT'S INCLUDED",
                style: dm(10, Tw.gray500, weight: bold, tracking: .1),
              ),
            ),
            const Expanded(child: Divider(color: _line)),
          ],
        ),
        const SizedBox(height: 16),
        PairGrid(
          gap: 8,
          children: [
            for (final (tag, text) in const [
              ('01', 'Data isolated per academy — never shared'),
              ('02', 'Live dashboard — squad check-ins in 30s'),
              ('03', 'Injury signals, ACWR & readiness scoring'),
              ('04', 'Parent recovery portal — included by default'),
            ])
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _panel,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _line),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tag,
                      style: bebas(14, Tw.indigo500.withValues(alpha: .6)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        text,
                        style: dm(
                          11,
                          Tw.gray500,
                          weight: FontWeight.w500,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );

  /// The legal pages open on the website, so there is only ever one version.
  Widget _links() => Column(
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final (i, (label, page)) in const [
            ('Terms', 'terms'),
            ('Privacy', 'privacy'),
            ('Refunds', 'refund'),
            ('Contact', 'contact'),
          ].indexed) ...[
            if (i > 0) Text('·', style: dm(10, Tw.gray700)),
            Semantics(
              link: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => launchUrl(
                  Uri.parse('${AppConfig.siteUrl}/$page'),
                  mode: LaunchMode.inAppBrowserView,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 14,
                  ),
                  child: Text(
                    label.toUpperCase(),
                    style: dm(10, Tw.gray500, weight: bold, tracking: .1),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      Text(
        'ATHLETEIQ · INDIA · © 2026',
        style: dm(11, Tw.gray700, weight: bold, tracking: .1),
      ),
    ],
  );
}

/// How far down the page you are, along the very top.
class _Progress extends StatelessWidget {
  const _Progress(this.scroll);

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: scroll,
      builder: (_, _) {
        final ready = scroll.hasClients && scroll.position.hasContentDimensions;
        final end = ready ? scroll.position.maxScrollExtent : 0.0;
        final at = end <= 0 ? 0.0 : (scroll.offset / end).clamp(0.0, 1.0);
        return Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: at.toDouble(),
            child: Container(
              height: 2,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Tw.indigo500, _violet, Tw.blue400],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _LiveDot extends StatelessWidget {
  const _LiveDot(this.colour);

  final Color colour;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 8,
    child: Drift(
      builder: (_, t, _) {
        final p = Curves.easeOut.transform((t / 1.5) % 1);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.scale(
              scale: 1 + .6 * p,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colour.withValues(alpha: .6 * (1 - p)),
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.expand(),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
              child: const SizedBox.expand(),
            ),
          ],
        );
      },
    ),
  );
}

/// The faint grid, the slow scan line and the sports floating behind it all.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  static const _sports = [
    ('⚽', .08, .15, 7),
    ('🏏', .88, .20, 9),
    ('⛸️', .15, .70, 11),
    ('🏸', .82, .65, 8),
    ('🏀', .50, .08, 10),
    ('🤸', .05, .45, 13),
    ('🎾', .92, .45, 7),
    ('🏊', .45, .85, 9),
  ];

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: _Grid())),
              Positioned.fill(
                child: Drift(
                  builder: (_, t, _) => CustomPaint(painter: _Scan(t)),
                ),
              ),
              for (final (i, (e, x, y, d)) in _sports.indexed)
                Positioned(
                  left: box.maxWidth * x,
                  top: box.maxHeight * y,
                  child: Drift(
                    child: Opacity(
                      opacity: .07,
                      child: Text(e, style: tx(24, Colors.white)),
                    ),
                    builder: (_, t, child) => Transform.translate(
                      offset: Offset(
                        0,
                        -6 + 6 * math.cos((t - i * .7) / d * math.pi * 2),
                      ),
                      child: child,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Grid extends CustomPainter {
  const _Grid();

  @override
  void paint(Canvas canvas, Size size) {
    void wash(Alignment centre, double w, double h, Color c) => canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: centre,
          radius: math.max(w, h),
          colors: [c, c.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    wash(const Alignment(.2, -1), .8, .6, Tw.indigo500.withValues(alpha: .08));
    wash(const Alignment(-.8, .6), .6, .5, Tw.blue500.withValues(alpha: .05));
    final line = Paint()..color = Colors.white.withValues(alpha: .018);
    for (var x = 59.0; x < size.width; x += 60) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), line);
    }
    for (var y = 59.0; y < size.height; y += 60) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), line);
    }
  }

  @override
  bool shouldRepaint(_Grid old) => false;
}

class _Scan extends CustomPainter {
  const _Scan(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final at = Rect.fromLTWH(
      0,
      size.height * (-.1 + 1.2 * ((t / 8) % 1)),
      size.width,
      1,
    );
    canvas.drawRect(
      at,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Tw.indigo500.withValues(alpha: 0),
            Tw.indigo500.withValues(alpha: .16),
            Tw.indigo500.withValues(alpha: 0),
          ],
        ).createShader(at),
    );
  }

  @override
  bool shouldRepaint(_Scan old) => old.t != t;
}
