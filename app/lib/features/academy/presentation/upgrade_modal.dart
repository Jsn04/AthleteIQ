import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/web/web_kit.dart';

/// Priced by size only. Both plans have every feature. The website's own
/// list (`UpgradeModal.jsx`): change both together.
const _features = [
  'Daily athlete check-ins',
  'AI readiness scores',
  'ACWR injury risk engine',
  'Deception flag analytics',
  'Bulk session logger',
  'AI session planner',
  'Weekly PDF reports',
  'Parent WhatsApp broadcast',
  'Coach ↔ athlete messaging',
  'Mental performance tools',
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
Future<void> showUpgrade(BuildContext context) => showWebModal<void>(
  context,
  colour: Tw.gray900,
  builder: (_) => const _Upgrade(),
);

/// Said when the server turns something down because the trial is over: the
/// plans for a coach, a plain notice for an athlete, who cannot pay.
Future<void> showAccessPaused(
  BuildContext context,
  String why, {
  required bool coach,
}) => coach
    ? showUpgrade(context)
    : showWebModal<void>(
        context,
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '🔒',
              textAlign: TextAlign.center,
              style: tx(30, Colors.white),
            ),
            const SizedBox(height: 12),
            Text(
              'Access paused',
              textAlign: TextAlign.center,
              style: tx(18, Colors.white, weight: black),
            ),
            const SizedBox(height: 8),
            Text(
              "$why Ask your coach to renew the academy's plan.",
              textAlign: TextAlign.center,
              style: tx(14, Tw.gray400),
            ),
            const SizedBox(height: 20),
            WebButton(
              'Got it',
              onTap: () => Navigator.of(context).pop(),
              fill: Tw.gray700,
              size: 14,
              wide: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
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

  Widget _switch(
    List<String> options,
    int on,
    ValueChanged<int> tap,
    double size,
  ) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Tw.gray800,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        for (final (i, o) in options.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              selected: i == on,
              child: WebButton(
                o,
                onTap: () => setState(() => tap(i)),
                size: size,
                weight: black,
                radius: 8,
                wide: true,
                fill: i == on ? Tw.indigo600 : Colors.transparent,
                colour: i == on ? Colors.white : Tw.gray500,
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _small(String text, {double size = 10}) =>
      Text(text, textAlign: TextAlign.center, style: tx(size, Tw.gray500));

  @override
  Widget build(BuildContext context) {
    final p = _plans[_plan];
    final price = _yearly ? p.year : p.month;
    final per = _yearly ? '/year' : '/month';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('🏆', textAlign: TextAlign.center, style: tx(36, Colors.white)),
        const SizedBox(height: 8),
        Text(
          'Choose Your Plan',
          textAlign: TextAlign.center,
          style: tx(24, Colors.white, weight: black),
        ),
        const SizedBox(height: 4),
        _small(
          'Every feature on both plans. Pick the one that fits your size.',
          size: 14,
        ),
        const SizedBox(height: 20),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: _switch(
              const ['Monthly', 'Annual · 2 months free'],
              _yearly ? 1 : 0,
              (i) => _yearly = i == 1,
              11,
            ),
          ),
        ),
        const SizedBox(height: 20),
        _switch([for (final p in _plans) p.name], _plan, (i) => _plan = i, 12),
        const SizedBox(height: 20),
        WebCard(
          padding: const EdgeInsets.all(20),
          colour: p.colour.withValues(alpha: .05),
          border: p.colour.withValues(alpha: .4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: tx(20, Colors.white, weight: black),
                        ),
                        const SizedBox(height: 4),
                        Text(p.cap, style: tx(12, Tw.gray400, weight: bold)),
                        const SizedBox(height: 2),
                        Text(p.note, style: tx(12, Tw.gray500)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: price,
                          children: [
                            TextSpan(
                              text: per,
                              style: tx(14, Tw.gray500, weight: bold),
                            ),
                          ],
                        ),
                        style: tx(30, Colors.white, weight: black),
                      ),
                      Text(
                        _yearly ? 'billed once a year' : 'billed monthly',
                        style: tx(10, Tw.gray500),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final f in _features)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Text('✓', style: tx(14, Tw.emerald400)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(f, style: tx(14, Tw.gray300))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        WebButton(
          'GET ${p.name.toUpperCase()} — $price${per.toUpperCase()} →',
          onTap: () => launchUrl(
            Uri.parse('${AppConfig.siteUrl}/academy-profile'),
            mode: LaunchMode.externalApplication,
          ),
          fill: Tw.indigo600,
          size: 14,
          weight: black,
          tracking: wider,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        const SizedBox(height: 12),
        _small('Opens athleteiqhq.com to pay'),
        const SizedBox(height: 4),
        _small('Secured by Razorpay · UPI, Cards, Netbanking, EMI'),
        const SizedBox(height: 12),
        WebButton(
          'More than 250 athletes? Talk to us about Institution',
          onTap: () => launchUrl(
            Uri.parse('${AppConfig.siteUrl}/contact'),
            mode: LaunchMode.externalApplication,
          ),
          colour: Tw.indigo400,
          size: 11,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 10),
        ),
        WebButton(
          'Maybe later',
          onTap: () => Navigator.of(context).pop(),
          colour: Tw.gray500,
          weight: FontWeight.w400,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ],
    );
  }
}
