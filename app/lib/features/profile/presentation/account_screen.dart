import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../auth/application/auth_providers.dart';
import '../../notifications/presentation/notifications.dart';
import '../../squad/application/squad_providers.dart';
import 'widgets/change_password.dart';
import 'widgets/settings_group.dart';

/// The last tab for a coach, a trainer or a parent.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider);
    if (me == null) return const SizedBox.shrink();
    final staff = me.isCoach;
    final left = me.trialDaysLeft;
    // Only the head coach of a sports academy has other coaches to look after.
    final sports = staff && !me.isGym && me.coachSport.isEmpty
        ? ({
            for (final a in ref.watch(squadProvider))
              if ('${a['sport'] ?? ''}'.trim().isNotEmpty)
                '${a['sport']}'.trim(),
          }.toList()..sort())
        : const <String>[];
    final role = me.isParent
        ? 'Parent of ${me.athleteName}'
        : me.isGym
        ? 'Trainer'
        : me.coachSport.isEmpty
        ? 'Head coach'
        : '${me.coachSport} coach';
    return AppPage(
      title: 'Account',
      children: [
        Stage(
          child: Row(
            children: [
              Avatar(me.academyName, size: 62),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      me.academyName.isEmpty ? 'Your academy' : me.academyName,
                      style: tx(
                        20,
                        Colors.white,
                        weight: bold,
                        tracking: tight,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(role, style: tx(14, Stage.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Gap(22),
        if (staff) ...[
          Group(
            title: 'Academy',
            children: [
              RowTile(
                'Academy and plan',
                icon: Icons.workspace_premium_outlined,
                value: me.plan == 'paid'
                    ? 'Pro'
                    : left == null
                    ? null
                    : left < 0
                    ? 'Trial over'
                    : '${left + 1} days left',
                onTap: () => context.push(AppRoutes.academy),
              ),
              RowTile(
                'Session planner',
                icon: Icons.event_note_outlined,
                tint: Tw.purple400,
                onTap: () => context.push(AppRoutes.planner),
              ),
              if (me.isGym)
                RowTile(
                  'Training log',
                  icon: Icons.menu_book_outlined,
                  tint: Tw.blue400,
                  onTap: () => context.push(AppRoutes.trainingLog),
                ),
              RowTile(
                'MindLab',
                icon: Icons.self_improvement_rounded,
                tint: Tw.emerald400,
                onTap: () => context.push(AppRoutes.meditation),
              ),
            ],
          ),
          const Gap(22),
        ],
        if (staff) ...[
          const NotificationsCard(),
          const Gap(22),
          Group(
            title: 'Sign-in',
            children: [
              RowTile(
                'Change password',
                icon: Icons.lock_outline_rounded,
                tint: me.firstPassword ? Tw.amber400 : null,
                sub: me.firstPassword ? 'Still the first one' : null,
                onTap: () => showChangePassword(context),
              ),
              if (sports.isNotEmpty)
                RowTile(
                  'Sport coaches',
                  icon: Icons.groups_outlined,
                  sub: 'Give each of them a password',
                  onTap: () => showSportPasswords(context, sports),
                ),
            ],
          ),
          const Gap(22),
        ],
        const AppearanceCard(),
        const Gap(22),
        const HelpAndLogout(),
      ],
    );
  }
}
