import '../../../core/widgets/controls.dart';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/motion.dart';
import '../application/auth_providers.dart';
import 'sign_in_sheet.dart';
import 'widgets/landing_parts.dart';
import 'widgets/landing_sections.dart';

/// The front door, for somebody who is not signed in.
///
/// This used to be the sign-in form on a page of its own, and the form took
/// the bottom half of the screen: everything saying what AthleteIQ is sat
/// below the fold, unread. The form now lives in a sheet behind one button,
/// and the page gets to do the job a landing page is for.
///
/// The first screen fits a 360x740 phone without scrolling, so the Sign in
/// button is there before anyone moves. Below it the page scrolls through
/// what the product is, who it is for and what is included; the sign-in
/// panel stays pinned over the top the whole way down.
// The landing hero's wash, kept local to this screen so the page matches
// the design exactly without moving the shared theme. Indigo-600 at the
// top right, through indigo-950, down to the website's background.
const _heroLight = Color(0xFF4F46E5);
const _heroMid = Color(0xFF1E1B4B);
const _heroDeep = Color(0xFF030712);

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _scroll = ScrollController();
  final _footerKey = GlobalKey();

  /// The panel's real height, once a frame has laid it out.
  double? _measuredFooter;

  /// Lives on the State so it is disposed with the page: a recogniser
  /// rebuilt each frame leaks its gesture arena entry.
  late final _trialTap = TapGestureRecognizer()
    ..onTap = () => _open(registering: true);

  /// How far down the page we are, for the compact top bar and for
  /// stopping the ticker and carousel once they are out of sight.
  double _offset = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final next = _scroll.offset;
      // Only rebuild around the thresholds that change something.
      final crossed =
          (_offset > 40) != (next > 40) || (_offset > 24) != (next > 24);
      _offset = next;
      if (crossed && mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Text scale or the safe area may have changed the panel's height.
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureFooter());
  }

  @override
  void dispose() {
    _trialTap.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _open({bool registering = false}) {
    HapticFeedback.mediumImpact();
    showSignInSheet(context, registering: registering);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(backendHealthProvider).value ?? false;
    final scrolled = _offset > 40;
    // Below the first screen there is no carousel to see, so it stops
    // rather than advancing against a scroll.
    final heroVisible = _offset < MediaQuery.sizeOf(context).height;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureFooter());

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _heroMid,
        body: Stack(
          children: [
            // One rich wash, light at the top right and deep at the
            // bottom. The website's grid is gone from this page: it and
            // the rings fight each other. Signed-in screens keep it.
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0.85, -0.75),
                    radius: 1.5,
                    colors: [_heroLight, _heroMid, _heroDeep],
                    stops: [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: CustomPaint(painter: IqRingsPainter()),
            ),
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Stack(
                    children: [
                      _page(heroVisible, online),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: _footer(),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: _compactBar(scrolled),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _page(bool heroVisible, bool online) => ListView(
    controller: _scroll,
    padding: EdgeInsets.only(bottom: _footerHeight(context) + 24),
    children: [
      SizedBox(
        // Exactly the window less the pinned panel: text at the top, the
        // carousel centred in what is left, nothing hidden.
        height: _firstScreenHeight(context),
        child: Builder(
          builder: (context) {
            // SAP's spacing is fixed, which suits its ~800-tall design
            // window. Below that the same stack is taller than the space
            // between the status bar and the panel, so the gaps and the
            // mark shrink together. The headline and tagline never do:
            // they are the only things here anyone reads.
            final h = _firstScreenHeight(context);
            final f = (h / 760).clamp(0.58, 1.0);
            return LayoutBuilder(
              builder: (context, box) => Column(
                children: [
                  SizedBox(height: 36 * f),
                  // The text takes most of the free space and scales down
                  // inside it if there is not enough; the rest becomes air
                  // below the carousel. An even split starved the text on
                  // a 640-tall phone and shrank the brand to nothing.
                  _Group(
                    child: BrandRow(online: online, markSize: 96 * f),
                  ),
                  SizedBox(height: 34 * f),
                  _Group(index: 1, child: HeadlineBlock(scale: f)),
                  SizedBox(height: 20 * f),
                  // Two even spacers, as on SAP: the carousel floats in
                  // the middle of what is left. Scaling the type with the
                  // page rather than wrapping it in a FittedBox is what
                  // makes that work -- a FittedBox shrinks to its slot,
                  // so every spare pixel collected under the tiles.
                  const Spacer(),
                  FadeSlideIn(
                    index: 2,
                    child: SportsCarousel(running: heroVisible),
                  ),
                  const Spacer(),
                  _learnMore(),
                ],
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 34),
      for (final section in [
        const HowItWorks(),
        const WhoItsFor(),
        const WhatYouGet(),
        const WhatsIncluded(),
        const SportsCovered(),
      ])
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 34),
          child: RevealOnScroll(child: section),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 30),
        child: RevealOnScroll(
          child: TrialCard(
            onStartTrial: () => _open(registering: true),
            onSeePlans: () => _openUrl(AppConfig.siteUrl),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 0),
        child: _pageFooter(),
      ),
    ],
  );

  /// The height the first screen gets: the window, less the pinned panel,
  /// so the Sign in button is on screen at rest rather than overlapping
  /// the carousel.
  double _firstScreenHeight(BuildContext context) {
    final m = MediaQuery.of(context);
    final left = m.size.height - m.viewPadding.top - _footerHeight(context);
    // Never negative, and never so short the hero has nowhere to go: a
    // tiny viewport should squeeze the hero, not invert the constraints.
    return left.clamp(320.0, double.infinity);
  }

  /// The panel sizes itself to its contents, as SAP's does, so the first
  /// screen cannot be worked out from a constant: at 1.3x text the helper
  /// line wraps and the panel grows. Measured after the first frame and
  /// fed back once, so the hero above it is never short or overlapped.
  double _footerHeight(BuildContext context) =>
      _measuredFooter ?? 118 + MediaQuery.viewPaddingOf(context).bottom;

  void _measureFooter() {
    final box = _footerKey.currentContext?.findRenderObject() as RenderBox?;
    final h = box?.size.height;
    if (h == null || !mounted) return;
    if (_measuredFooter == null || (_measuredFooter! - h).abs() > 0.5) {
      setState(() => _measuredFooter = h);
    }
  }

  /// Scrolls to the sections below. Dropped on a short phone, where the
  /// first screen has no room to spare and the scroll speaks for itself.
  Widget _learnMore() {
    if (MediaQuery.sizeOf(context).height < 700) {
      return const SizedBox(height: 8);
    }
    return AnimatedOpacity(
      opacity: _offset > 24 ? 0 : 1,
      duration: const Duration(milliseconds: 200),
      child: TextButton(
        onPressed: () => _scroll.animateTo(
          _firstScreenHeight(context),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
        ),
        child: Text(
          '\u2193  Learn more',
          style: AppType.body(
            13,
            weight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      ),
    );
  }

  /// Appears over the top bar once the hero has scrolled away, so the
  /// wordmark and a way in are always on screen.
  Widget _compactBar(bool scrolled) => IgnorePointer(
    ignoring: !scrolled,
    child: AnimatedOpacity(
      opacity: scrolled ? 1 : 0,
      duration: const Duration(milliseconds: 220),
      child: Container(
        padding: EdgeInsets.fromLTRB(22, 8, 14, 8),
        decoration: BoxDecoration(
          color: AppColors.background.withValues(alpha: 0.88),
          border: Border(bottom: BorderSide(color: AppColors.hairline)),
        ),
        child: Row(
          children: [
            const AppLockup(size: 26),
            const Spacer(),
            TextButton(
              onPressed: _open,
              child: Text(
                'Sign in',
                style: AppType.body(
                  14,
                  weight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _pageFooter() => Column(
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        children: [
          for (final link in const [
            ('Terms', 'terms'),
            ('Privacy', 'privacy'),
            ('Refunds', 'refund'),
            ('Contact', 'contact'),
          ]) ...[
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              // The in-app pages, which exist for all four.
              onPressed: () => context.push(AppRoutes.legalPage(link.$2)),
              child: Text(
                link.$1,
                style: AppType.body(12.5, color: AppColors.inkMuted),
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 6),
      Text(
        'ATHLETEIQ · INDIA · © 2026',
        style: AppType.body(11, color: AppColors.inkFaint),
      ),
      Text(
        'Version ${AppConfig.appVersion}',
        style: AppType.body(10.5, color: AppColors.inkFaint),
      ),
    ],
  );

  /// A solid white panel with rounded top corners, as on SAP.
  ///
  /// White rather than another dark surface on purpose: against the indigo
  /// wash it reads as a separate, physical thing the page rests on, which
  /// is most of why SAP's footer looks placed rather than floating.
  Widget _footer() => KeyedSubtree(
    // A stable name for the panel, so a test can measure it without
    // reaching for the private key used to size the hero.
    key: const Key('landing-footer'),
    child: _footerPanel(),
  );

  Widget _footerPanel() => Container(
    key: _footerKey,
    width: double.infinity,
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    padding: EdgeInsets.fromLTRB(
      16,
      18,
      16,
      14 + MediaQuery.viewPaddingOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The same solid primary button as the rest of the app. The
        // gradient, the indigo glow and the two icons were specified by
        // the earlier landing brief, but a sign-in button that behaves
        // differently from every other primary button is exactly the
        // inconsistency the control system is there to remove.
        SizedBox(
          width: double.infinity,
          child: PrimaryButton(
            key: const Key('landing-sign-in'),
            label: 'Sign in',
            height: 56,
            onTap: _open,
          ),
        ),
        const SizedBox(height: 10),
        // Dark text on the white panel. Only the trial half is tappable,
        // so the line reads as a sentence rather than a second button.
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'New academy? '),
              TextSpan(
                text: 'Start a 14-day trial',
                style: TextStyle(
                  color: const Color(0xFF4F46E5),
                  fontWeight: FontWeight.w700,
                ),
                recognizer: _trialTap,
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: AppType.body(13, color: const Color(0xFF666666)),
        ),
      ],
    ),
  );
}

/// A block of the top text: page margins plus the entrance animation.
class _Group extends StatelessWidget {
  const _Group({required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: FadeSlideIn(index: index, child: child),
  );
}

/// The brand, as the hero: the wordmark in two colours beside a large
/// mark. SAP's landing page leads with its badge at 106 px, and that is
/// most of why it reads as finished rather than as a form with a logo.
class BrandRow extends StatelessWidget {
  const BrandRow({super.key, required this.online, this.markSize = 96});

  final bool online;

  /// Shrinks with the page on a short phone, so the brand keeps its
  /// share of the screen rather than crowding the headline off it.
  final double markSize;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(
                      text: 'ATHLETE',
                      style: TextStyle(color: Colors.white),
                    ),
                    TextSpan(
                      text: 'IQ',
                      // Indigo-300, the lighter end of the brand ramp, so
                      // it reads against the indigo wash behind it.
                      style: TextStyle(color: const Color(0xFFA5B4FC)),
                    ),
                  ],
                ),
                style: AppType.display(42 * (markSize / 96))
                    .copyWith(height: 1.0),
              ),
            ),
            if (online) ...[
              const SizedBox(height: 6),
              // A dot and a word under the name, rather than a pill in the
              // corner competing with the mark. Scaled down rather than
              // ellipsised: at 1.3x text the line is 16 px wider than the
              // space beside a 96 px mark, and "System onlin…" is worse
              // than two points of type.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'System online',
                      style: AppType.body(
                        12,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(width: 12),
      AppMark(size: markSize),
    ],
  );
}

/// Two lines, the second in indigo-300, then a short white rule and the
/// tagline. DM Sans 800 here because the wordmark above is Bebas: SAP
/// pairs one condensed face with one that is not.
class HeadlineBlock extends StatelessWidget {
  const HeadlineBlock({super.key, this.scale = 1});

  /// Shrinks the type on a short phone so the block fits without a
  /// FittedBox. See the spacers in _page for why that matters.
  final double scale;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(
            children: [
              const TextSpan(
                text: 'Know every athlete.\n',
                style: TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: 'Every session.',
                style: TextStyle(color: const Color(0xFFA5B4FC)),
              ),
            ],
          ),
          style: AppType.body(
            32,
            weight: FontWeight.w800,
          ).copyWith(height: 1.12, letterSpacing: -0.8),
        ),
      ),
      SizedBox(height: 20 * scale),
      Container(
        width: 44 * scale,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      SizedBox(height: 14 * scale),
      Text(
        'Full squad wellness, workload data and injury signals — in one '
        'place.',
        style: AppType.body(
          17.5 * scale,
          weight: FontWeight.w500,
          color: Colors.white.withValues(alpha: 0.95),
        ).copyWith(height: 1.4),
      ),
    ],
  );
}
