import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../auth/application/auth_providers.dart';
import 'upgrade_modal.dart';

/// The academy, its plan and its trial.
class AcademyProfileScreen extends ConsumerWidget {
  const AcademyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final name = me.academyName.isEmpty ? 'Your academy' : me.academyName;
    final paid = me.plan == 'paid';
    final left = me.trialTimeLeft;
    final running = left != null && !left.isNegative;
    final over = !paid && !running;
    final days = running ? (left.inMinutes / (24 * 60)).ceil() : 0;
    final ends = DateTime.tryParse(me.trialEndsAt ?? '')?.toLocal();
    final since = running ? 1 - days / 14 : 1.0;

    return AppPage(
      title: 'Academy',
      sub: 'Your details and plan',
      pacer: !me.needsRole,
      children: [
        Stage(
          light: over ? const Color(0xFFFB7185) : const Color(0xFF818CF8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Avatar(name, size: 60),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      name,
                      style: tx(
                        21,
                        Colors.white,
                        weight: bold,
                        tracking: tight,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      paid
                          ? 'Pro plan'
                          : over
                          ? 'Your trial has ended'
                          : '$days day${days == 1 ? '' : 's'} left in your trial',
                      style: tx(16, Colors.white, weight: semibold),
                    ),
                  ),
                  if (paid)
                    const Icon(
                      Icons.verified_rounded,
                      color: Color(0xFF34D399),
                    ),
                ],
              ),
              if (!paid) ...[
                const SizedBox(height: 12),
                GrowBar(
                  value: since.clamp(.02, 1).toDouble(),
                  colour: over
                      ? Tw.rose500
                      : days <= 3
                      ? Tw.amber500
                      : Tw.indigo500,
                  track: Stage.track,
                ),
                const SizedBox(height: 10),
              ],
              Text(
                paid
                    ? 'Everything is open to your academy.'
                    : over
                    ? 'Your data is safe. Pick a plan to carry on coaching.'
                    : 'Ends on ${DateFormat('d MMMM yyyy').format(ends!)}. Everything is open until then.',
                style: tx(14, Stage.muted, height: 1.5),
              ),
              const SizedBox(height: 20),
              AppButton(
                paid ? 'Change plan' : 'See plans',
                onTap: () => showUpgrade(context),
                fill: Tw.indigo600,
                wide: true,
              ),
            ],
          ),
        ),
        const Gap(22),
        Group(
          title: 'What you can use',
          children: [
            for (final (feature, icon, always) in const [
              ('Athletes and attendance', Icons.groups_outlined, true),
              ('Daily check-ins', Icons.bolt_rounded, false),
              (
                'Ready to train and injury risk scores',
                Icons.insights_rounded,
                false,
              ),
              ('Session planner', Icons.event_note_outlined, false),
              ('MindLab', Icons.self_improvement_rounded, false),
              ('Parent view', Icons.favorite_border_rounded, true),
            ])
              RowTile(
                feature,
                icon: icon,
                trailing: Icon(
                  always || !over
                      ? Icons.check_circle_rounded
                      : Icons.lock_outline_rounded,
                  size: 20,
                  color: always || !over ? Tw.emerald500 : Tw.gray500,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
