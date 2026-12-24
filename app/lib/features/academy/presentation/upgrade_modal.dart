import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/live_motion.dart';
import '../../../core/widgets/motion.dart' show PressScale, stillness;

/// Priced by size only. Both plans have every feature. The website's own
/// list (`UpgradeModal.jsx`): change both together.
const _features = [
  'Daily check-ins and ready to train scores',
  'Injury risk from training load',
  'A flag when effort and energy disagree',
  'Session planner and squad logging',
  'Weekly PDF reports',
  'WhatsApp updates to parents',
  'Messages with every athlete',
  'MindLab for focus and recovery',
];

const _plans = [
  (
    name: 'Coach',
    cap: 'Up to 60 athletes',
    note: 'For a single coach or small academy',
    month: '₹1,999',
    year: '₹19,999',
    colour: Tw.emerald500,
  ),
  (
    name: 'Academy',
    cap: 'Up to 250 athletes',
    note: 'For multi-sport academies',
    month: '₹4,999',
    year: '₹49,999',
    colour: Tw.sky500,
  ),
];

/// The plans. Paying happens on the website, where Razorpay is set up.
Future<void> showUpgrade(BuildContext context) =>
    showSheet<void>(context, builder: (_) => const _Upgrade());

/// Said when the server turns something down because the trial is over: the
/// plans for a coach, a plain notice for an athlete, who cannot pay.
Future<void> showAccessPaused(
  BuildContext context,
  String why, {
  required bool coach,
}) => coach
    ? showUpgrade(context)
    : showSheet<void>(
        context,
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            const Center(
              child: Icon(
                Icons.lock_clock_outlined,
                size: 46,
                color: Tw.amber500,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Access paused',
              textAlign: TextAlign.center,
              style: tx(21, Tw.ink, weight: bold, tracking: tight),
            ),
            const SizedBox(height: 8),
            Text(
              "$why Ask your coach to renew the academy's plan.",
              textAlign: TextAlign.center,
              style: tx(15, Tw.gray400, height: 1.5),
            ),
            const SizedBox(height: 24),
            AppButton(
              'OK',
              onTap: () => Navigator.of(context).pop(),
              fill: Tw.indigo600,
              wide: true,
            ),
          ],
        ),
      );

/// Listens for that refusal from anywhere in the app. [page] gives it
/// somewhere to open the notice, since it sits above every page.
class AccessGate extends ConsumerWidget {
  const AccessGate({
    super.key,
    required this.page,
    required this.coach,
    required this.child,
  });

  final GlobalKey<NavigatorState> page;
  final bool Function() coach;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(accessPausedProvider, (before, why) async {
      final at = page.currentContext;
      if (why == null || before != null || at == null) return;
      await showAccessPaused(at, why, coach: coach());
      ref.read(accessPausedProvider.notifier).clear();
    });
    return child;
  }
}

class _Upgrade extends StatefulWidget {
  const _Upgrade();

  @override
  State<_Upgrade> createState() => _UpgradeState();
}

class _UpgradeState extends State<_Upgrade> {
  int _plan = 0;
  bool _yearly = true;

  @override
  Widget build(BuildContext context) {
    final p = _plans[_plan];
    final price = _yearly ? p.year : p.month;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader(
          'Choose your plan',
          sub: 'Every feature is on both. Pick the one that fits your size.',
        ),
        GlideBar(
          options: const ['Monthly', 'Yearly, 2 months free'],
          picked: _yearly ? 1 : 0,
          onPick: (i) => setState(() => _yearly = i == 1),
        ),
        const SizedBox(height: 16),
        for (final (i, plan) in _plans.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _option(
              i,
              plan.name,
              plan.cap,
              plan.note,
              _yearly ? plan.year : plan.month,
              plan.colour,
            ),
          ),
        const SizedBox(height: 10),
        for (final f in _features)
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 4),
            child: Row(
              children: [
                Icon(Icons.check_rounded, size: 19, color: Tw.emerald400),
                const SizedBox(width: 12),
                Expanded(child: Text(f, style: tx(14.5, Tw.gray300))),
              ],
            ),
          ),
        const SizedBox(height: 24),
        AppButton(
          'Get ${p.name} for $price',
          onTap: () => launchUrl(
            Uri.parse('${AppConfig.siteUrl}/academy-profile'),
            mode: LaunchMode.externalApplication,
          ),
          fill: Tw.indigo600,
          wide: true,
        ),
        const SizedBox(height: 12),
        Text(
          'You pay on athleteiqhq.com, through Razorpay. UPI, cards, netbanking and EMI all work.',
          textAlign: TextAlign.center,
          style: tx(13, Tw.gray500, height: 1.5),
        ),
        const SizedBox(height: 8),
        AppButton(
          'More than 250 athletes? Talk to us',
          onTap: () => launchUrl(
            Uri.parse('${AppConfig.siteUrl}/contact'),
            mode: LaunchMode.externalApplication,
          ),
          colour: Tw.indigo400,
          wide: true,
        ),
      ],
    );
  }

  Widget _option(
    int i,
    String name,
    String cap,
    String note,
    String price,
    Color colour,
  ) {
    final on = i == _plan;
    return Semantics(
      container: true,
      button: true,
      selected: on,
      child: PressScale(
        scale: .98,
        haptic: HapticFeedback.selectionClick,
        onTap: () => setState(() => _plan = i),
        child: AnimatedContainer(
          duration: Duration(milliseconds: stillness(context) ? 0 : 240),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: on ? colour.withValues(alpha: .1) : Tw.gray850,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: on ? colour : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: tx(18, Tw.ink, weight: bold)),
                    Text(
                      cap,
                      style: tx(14, Tw.gray300, weight: FontWeight.w500),
                    ),
                    Text(note, style: tx(13, Tw.gray500, height: 1.4)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    price,
                    style: tx(21, Tw.ink, weight: bold, tracking: tight),
                  ),
                  Text(
                    _yearly ? 'a year' : 'a month',
                    style: tx(13, Tw.gray500),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
