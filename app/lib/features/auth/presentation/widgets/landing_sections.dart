import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/sport_style.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/controls.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/ui_kit.dart';

/// The written half of the signed-out page.
///
/// Every sentence here is taken from the website's own copy or describes a
/// screen that exists in this app. Nothing is a claim about customers,
/// results or numbers.

/// An eyebrow and a title, announced to a screen reader as a heading.
class SectionHead extends StatelessWidget {
  const SectionHead({super.key, required this.eyebrow, required this.title});

  final String eyebrow;
  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: AppType.body(
            11,
            weight: FontWeight.w700,
            color: AppColors.primaryDark,
          ).copyWith(letterSpacing: 1.6),
        ),
        const SizedBox(height: 7),
        Text(title, style: AppType.display(30)),
        const SizedBox(height: 16),
      ],
    ),
  );
}

/// Fades and slides a section in the first time it is scrolled into view.
class RevealOnScroll extends StatefulWidget {
  const RevealOnScroll({super.key, required this.child});

  final Widget child;

  @override
  State<RevealOnScroll> createState() => _RevealOnScrollState();
}

class _RevealOnScrollState extends State<RevealOnScroll> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    if (stillness(context)) return widget.child;
    return _VisibilityProbe(
      onEnter: () {
        if (!_shown && mounted) setState(() => _shown = true);
      },
      child: AnimatedSlide(
        offset: _shown ? Offset.zero : const Offset(0, 0.06),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: _shown ? 1 : 0,
          duration: const Duration(milliseconds: 420),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Fires once the widget's box overlaps the viewport.
///
/// A scroll notification rather than a package: the page has one scroll
/// view and the sections are cheap to measure.
class _VisibilityProbe extends StatefulWidget {
  const _VisibilityProbe({required this.child, required this.onEnter});

  final Widget child;
  final VoidCallback onEnter;

  @override
  State<_VisibilityProbe> createState() => _VisibilityProbeState();
}

class _VisibilityProbeState extends State<_VisibilityProbe> {
  ScrollPosition? _position;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Listen to the enclosing scrollable's position, not to notifications.
    // A NotificationListener only hears its own descendants, and the list
    // that scrolls this section is above it, so nothing ever arrived and
    // every section stayed at opacity zero.
    final next = Scrollable.maybeOf(context)?.position;
    if (next == _position) return;
    _position?.removeListener(_check);
    _position = next?..addListener(_check);
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final screen = MediaQuery.sizeOf(context).height;
    // A little before it is fully on screen, so the motion is finishing
    // as the section arrives rather than starting then.
    if (top < screen * 0.92) widget.onEnter();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ---------------------------------------------------------------------------
// 1. How it works
// ---------------------------------------------------------------------------

/// Three steps, each describing a screen that exists: the athlete check-in
/// (sleep, energy, soreness, mood), the coach's squad dashboard (readiness
/// score and injury signals), and the planner, bulk log and broadcast.
class HowItWorks extends StatelessWidget {
  const HowItWorks({super.key});

  static const _steps = [
    (
      '01',
      'Athletes check in',
      'A 30-second check-in on sleep, energy, soreness and mood, from '
          'their own phone.',
    ),
    (
      '02',
      'You see who is ready',
      'Every athlete gets a readiness score and injury signals from their '
          'training load and wellness, on your dashboard.',
    ),
    (
      '03',
      'You plan and act',
      'Build the session around the squad\'s readiness, log it for '
          'everyone in one go, and send parents an update.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionHead(eyebrow: 'HOW IT WORKS', title: 'THREE MINUTES A DAY'),
      for (var i = 0; i < _steps.length; i++)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Text(
                    _steps[i].$1,
                    style: AppType.display(22, color: AppColors.primaryDark),
                  ),
                  if (i < _steps.length - 1)
                    Expanded(
                      child: Container(
                        width: 1.4,
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        color: AppColors.primary.withValues(alpha: 0.35),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: i < _steps.length - 1 ? 22 : 0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _steps[i].$2,
                        style: AppType.body(
                          15,
                          weight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(_steps[i].$3, style: AppType.body(13.5)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

// ---------------------------------------------------------------------------
// 2. Who it's for
// ---------------------------------------------------------------------------

/// The three roles the app actually signs in: coach, athlete and parent.
class WhoItsFor extends StatelessWidget {
  const WhoItsFor({super.key});

  static const _roles = [
    (
      Icons.insights_rounded,
      'Coaches',
      'Squad dashboard, readiness and injury signals.\n'
          'Session planner, bulk logging and parent broadcast.',
    ),
    (
      Icons.person_rounded,
      'Athletes',
      'A daily check-in and their own readiness.\n'
          'Weekly report, and guided breathing before a trial.',
    ),
    (
      Icons.family_restroom_rounded,
      'Parents',
      'A recovery view of how their child is holding up.\n'
          'Updates from the coach.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 620;
    final cards = [
      for (final r in _roles)
        _RoleCard(icon: r.$1, title: r.$2, lines: r.$3, wide: wide),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHead(eyebrow: 'BUILT FOR', title: 'THE WHOLE TEAM'),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final c in cards)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: c,
                  ),
                ),
            ],
          )
        else
          for (final c in cards)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: c),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.lines,
    required this.wide,
  });

  final IconData icon;
  final String title;
  final String lines;
  final bool wide;

  @override
  Widget build(BuildContext context) => AppSurface(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: AppColors.primaryDark),
        const SizedBox(height: 10),
        Text(title, style: AppType.display(19)),
        const SizedBox(height: 5),
        Text(lines, style: AppType.body(13, height: 1.45)),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// 3. What you get
// ---------------------------------------------------------------------------

/// The website's own feature ticker, as a grid you can read at a glance.
/// Vitals scan and the weekly report are in here because both ship in the
/// app today: Academy → Vitals scan, and the athlete's weekly report.
class WhatYouGet extends StatelessWidget {
  const WhatYouGet({super.key});

  static const _items = [
    (
      Icons.monitor_weight_rounded,
      'Workload management',
      'Session load and ACWR, with the safe range marked.',
    ),
    (
      Icons.warning_amber_rounded,
      'Injury signals',
      'Flags drawn from load, sleep and soreness.',
    ),
    (
      Icons.speed_rounded,
      'Readiness scores',
      'A 0-100 score for every athlete, every day.',
    ),
    (
      Icons.event_note_rounded,
      'Session planning',
      'Sessions built around today\'s readiness.',
    ),
    (
      Icons.playlist_add_check_rounded,
      'Session logging',
      'The whole squad logged in one go.',
    ),
    (
      Icons.campaign_rounded,
      'Parent insights',
      'Updates a parent can actually read.',
    ),
    (
      Icons.self_improvement_rounded,
      'Mental performance',
      'Breathing and visualisation before a trial.',
    ),
    (
      Icons.insights_rounded,
      'Squad analytics',
      'Trends per athlete and per sport.',
    ),
    (
      Icons.monitor_heart_rounded,
      'Vitals scan',
      'Resting heart rate from the phone camera.',
    ),
    (
      Icons.description_rounded,
      'Weekly report',
      'A week in one page, ready to share.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final columns = MediaQuery.sizeOf(context).width >= 620 ? 3 : 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHead(
          eyebrow: 'WHAT YOU GET',
          title: 'EVERYTHING IN ONE PLACE',
        ),
        LayoutBuilder(
          builder: (context, c) {
            const gap = 10.0;
            final w = (c.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final i in _items)
                  SizedBox(
                    width: w,
                    child: _FeatureTile(icon: i.$1, name: i.$2, note: i.$3),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.name,
    required this.note,
  });

  final IconData icon;
  final String name;
  final String note;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: Brand.fill03,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.hairline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: AppColors.inkMuted),
        const SizedBox(height: 9),
        Text(
          name,
          style: AppType.body(
            13.5,
            weight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(note, style: AppType.body(12, height: 1.4)),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// 4. What's included
// ---------------------------------------------------------------------------

/// The website's four lines, word for word.
class WhatsIncluded extends StatelessWidget {
  const WhatsIncluded({super.key});

  static const _lines = [
    'Data isolated per academy — never shared',
    'Live dashboard — squad check-ins in 30s',
    'Injury signals, ACWR & readiness scoring',
    'Parent recovery portal — included by default',
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionHead(eyebrow: "WHAT'S INCLUDED", title: 'IN EVERY ACADEMY'),
      for (final line in _lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: AppColors.success,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  line,
                  style: AppType.body(13.5, color: AppColors.ink),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

// ---------------------------------------------------------------------------
// 5. Sports covered
// ---------------------------------------------------------------------------

/// Every sport the app has a mark for, so somebody can find theirs without
/// waiting for the carousel to come round.
class SportsCovered extends StatelessWidget {
  const SportsCovered({super.key});

  static const sports = [
    'Athletics',
    'Badminton',
    'Basketball',
    'Boxing',
    'Cricket',
    'Cycling',
    'Football',
    'Gymnastics',
    'Hockey',
    'Judo',
    'Kabaddi',
    'Karate',
    'Rowing',
    'Shooting',
    'Skating',
    'Swimming',
    'Table tennis',
    'Taekwondo',
    'Tennis',
    'Volleyball',
    'Weightlifting',
    'Wrestling',
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionHead(eyebrow: '15+ SPORTS', title: 'WHATEVER YOUR SPORT'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final sport in sports)
            Semantics(
              label: sport,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 7, 13, 7),
                decoration: BoxDecoration(
                  color: Brand.fill03,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      styleForSport(sport).icon,
                      size: 15,
                      color: styleForSport(sport).tint,
                    ),
                    const SizedBox(width: 7),
                    Text(sport, style: AppType.body(12.5)),
                  ],
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// 6. Trial
// ---------------------------------------------------------------------------

class TrialCard extends StatelessWidget {
  const TrialCard({
    super.key,
    required this.onStartTrial,
    required this.onSeePlans,
  });

  final VoidCallback onStartTrial;
  final VoidCallback onSeePlans;

  @override
  Widget build(BuildContext context) => AppSurface(
    padding: const EdgeInsets.all(18),
    borderColor: AppColors.primary.withValues(alpha: 0.3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('START FREE FOR 14 DAYS', style: AppType.display(24)),
        const SizedBox(height: 7),
        Text(
          // The first sentence is the sign-up sheet's own wording.
          'No card needed. Your data is yours, isolated from every other '
          'academy. Plans and payment live on athleteiqhq.com.',
          style: AppType.body(13.5),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: GhostButton(label: 'Start a trial', onTap: onStartTrial),
            ),
            const SizedBox(width: 10),
            TextButton(
              onPressed: onSeePlans,
              child: Text(
                'See plans',
                style: AppType.body(13.5, color: AppColors.primaryDark),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
