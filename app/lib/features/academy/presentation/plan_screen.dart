import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';
import '../../squad/application/squad_providers.dart';

/// What a plan costs, and what it covers.
///
/// Checkout stays on the website on purpose: no card details ever pass
/// through this app, which keeps the APK out of scope for anything that
/// touches payment data.
class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  static const _tiers = [
    (
      'Coach',
      'Up to 60 athletes',
      '₹1,999',
      '₹19,999',
      [
        'One coach, one squad',
        'Everything in the app',
        'Weekly parent reports',
      ],
    ),
    (
      'Academy',
      'Up to 250 athletes',
      '₹4,999',
      '₹49,999',
      [
        'Multiple sports and squads',
        'Everything in the app',
        'Priority support',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final count = (ref.watch(squadProvider).value ?? const []).length;

    return AppScaffold(
      header: const AppHeader(
        title: 'Plans',
        eyebrow: 'Priced by size',
        back: true,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
        children: [
          Text(
            'Every tier has every feature. You pay more only because there '
            'are more people on the books — nothing is held back.',
            style: AppType.body(13.5),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < _tiers.length; i++)
            FadeSlideIn(
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TierCard(tier: _tiers[i], current: _fits(count, i)),
              ),
            ),
          FadeSlideIn(
            index: 2,
            child: AppSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('INSTITUTION', style: AppType.display(22)),
                  const SizedBox(height: 4),
                  Text(
                    'Over 250 athletes, or several centres. Priced per setup '
                    '— talk to us.',
                    style: AppType.body(13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          PrimaryButton(
            label: 'Pay on the website',
            icon: Icons.open_in_new_rounded,
            onTap: () => launchUrl(
              Uri.parse(AppConfig.siteUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Payment happens on ${AppConfig.siteUrl.replaceFirst('https://', '')} '
            'so no card details go through the app. Sign in there as '
            '${session?.academyName ?? 'your academy'}.',
            textAlign: TextAlign.center,
            style: AppType.body(12, color: AppColors.inkFaint),
          ),
        ],
      ),
    );
  }

  static bool _fits(int count, int index) =>
      index == 0 ? count <= 60 : count > 60 && count <= 250;
}

class _TierCard extends StatelessWidget {
  const _TierCard({required this.tier, required this.current});

  final (String, String, String, String, List<String>) tier;
  final bool current;

  @override
  Widget build(BuildContext context) => AppSurface(
    borderColor: current ? AppColors.primary : null,
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(tier.$1.toUpperCase(), style: AppType.display(26)),
            const SizedBox(width: 10),
            if (current) SoftPill(label: 'Your size', dot: true),
          ],
        ),
        const SizedBox(height: 2),
        Text(tier.$2, style: AppType.body(13)),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(tier.$3, style: AppType.numeral(38)),
            Text(' /month', style: AppType.body(13)),
          ],
        ),
        Text('or ${tier.$4} a year', style: AppType.body(12.5)),
        const SizedBox(height: 16),
        for (final line in tier.$5)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              children: [
                Icon(Icons.check_rounded, size: 15, color: AppColors.success),
                const SizedBox(width: 9),
                Expanded(child: Text(line, style: AppType.body(13))),
              ],
            ),
          ),
      ],
    ),
  );
}
