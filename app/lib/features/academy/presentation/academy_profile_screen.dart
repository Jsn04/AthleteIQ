import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/web/nav.dart';
import '../../../core/web/web_kit.dart';
import '../../auth/application/auth_providers.dart';
import 'upgrade_modal.dart';

/// The academy, its plan and its trial: `/academy-profile` on the website.
class AcademyProfileScreen extends ConsumerWidget {
  const AcademyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final name = me.academyName.isEmpty ? 'Unknown Academy' : me.academyName;
    final paid = me.plan == 'paid';
    final left = me.trialTimeLeft;
    final running = left != null && !left.isNegative;
    final over = !paid && !running;
    final days = running ? (left.inMinutes / (24 * 60)).ceil() : 0;
    final ends = DateTime.tryParse(me.trialEndsAt ?? '')?.toLocal();
    final tint = over ? Tw.red500 : Tw.indigo500;

    Widget box(String title, Widget child, {Color? tone}) => WebCard.inset(
      colour: tone?.withValues(alpha: .1) ?? Tw.gray900,
      border: tone?.withValues(alpha: .2) ?? Tw.gray700,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Label(title, weight: bold),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: child),
        ],
      ),
    );

    return WebPage(
      padding: 24,
      pacer: !me.needsRole,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WebLogo(height: 32, onTap: () => goHome(context)),
                  const SizedBox(height: 16),
                  RisingTitle(
                    'Academy Profile',
                    style: tx(30, Colors.white, weight: black, tracking: tight),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your academy details and plan',
                    style: tx(14, Tw.gray500),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            QuietButton(
              me.needsRole ? '← Back' : '← Dashboard',
              onTap: () => goHome(context),
            ),
          ],
        ),
        const Gap(32),
        WebCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Tw.indigo500.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Tw.indigo500.withValues(alpha: .2),
                      ),
                    ),
                    child: Text(
                      name[0].toUpperCase(),
                      style: tx(24, Tw.indigo400, weight: black),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: tx(20, Colors.white, weight: black)),
                        const SizedBox(height: 2),
                        const Label('Academy', size: 12, weight: bold),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              box(
                'Current Plan',
                Tag(
                  paid ? '✅ Pro' : 'Free Trial',
                  colour: paid ? Tw.emerald400 : Tw.indigo400,
                  size: 14,
                  weight: black,
                  tracking: wider,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (!paid) ...[
                box(
                  'Trial Status',
                  over
                      ? Text(
                          '❌ Trial Expired',
                          style: tx(14, Tw.red400, weight: black),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$days day${days == 1 ? '' : 's'} remaining',
                              style: tx(
                                14,
                                days <= 3 ? Tw.amber400 : Colors.white,
                                weight: black,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Expires ${DateFormat('d MMMM yyyy').format(ends!)}',
                              style: tx(12, Tw.gray500),
                            ),
                          ],
                        ),
                  tone: over
                      ? Tw.red500
                      : days <= 3
                      ? Tw.amber500
                      : null,
                ),
                const SizedBox(height: 12),
              ],
              box(
                'Features',
                Column(
                  children: [
                    for (final (feature, always) in const [
                      ('Athlete Management', true),
                      ('Wellness Check-ins', false),
                      ('AI Insights', false),
                      ('Session Planner', false),
                      ('Mental Performance', false),
                      ('Parent Portal', true),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                feature,
                                style: tx(
                                  14,
                                  always || !over ? Colors.white : Tw.gray500,
                                  weight: bold,
                                ),
                              ),
                            ),
                            Text(
                              always || !over ? '✅' : '🔒',
                              style: tx(12, Colors.white),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Gap(16),
        WebCard(
          colour: tint.withValues(alpha: .1),
          border: tint.withValues(alpha: .2),
          child: Column(
            children: [
              Text(
                paid
                    ? 'Upgrade Your Plan'
                    : over
                    ? 'Your trial has ended'
                    : 'Upgrade to Pro',
                style: tx(18, Colors.white, weight: black),
              ),
              const SizedBox(height: 4),
              Text(
                paid
                    ? 'Move to a higher plan for more features and priority support.'
                    : over
                    ? 'Your data is safe. Contact us to continue coaching.'
                    : 'Unlock unlimited access for your academy.',
                textAlign: TextAlign.center,
                style: tx(14, Tw.gray400),
              ),
              const SizedBox(height: 16),
              WebButton(
                'View Plans & Upgrade →',
                onTap: () => showUpgrade(context),
                fill: Tw.indigo600,
                size: 14,
                weight: black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
