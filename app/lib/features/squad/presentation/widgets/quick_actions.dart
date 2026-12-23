import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/nav.dart';
import '../../../../core/utils/json.dart';
import '../../../auth/application/auth_providers.dart';
import '../../../gym/presentation/widgets/gym_log_modal.dart';
import '../../../sessions/presentation/bulk_log_modal.dart';
import '../../application/squad_providers.dart';
import 'add_athlete.dart';
import 'broadcast_modal.dart';

/// Writes down today's session for everybody marked present.
void logSession(BuildContext context, WidgetRef ref) {
  final present = ref.read(presentProvider);
  if (present.isEmpty) {
    say(
      context,
      'Mark at least one athlete as present first. The session is logged for whoever was there.',
    );
    return;
  }
  if (requireAccess(ref)) showBulkLog(context, present);
}

/// A gym logs one member at a time, so it asks who.
Future<void> _logMember(BuildContext context, WidgetRef ref) async {
  final members = ref.read(squadProvider);
  if (members.isEmpty) {
    return say(context, 'Add a member first.');
  }
  final who = await pickOne<Json>(
    context,
    options: members,
    label: (m) => '${m['name']}',
    title: 'Who trained?',
  );
  if (who == null || !context.mounted || !requireAccess(ref)) return;
  await showGymLog(context, '${who['name']}');
}

/// Behind the button in the middle of the bar: what staff do most.
Future<void> showQuickActions(BuildContext context, WidgetRef ref) async {
  final gym = ref.read(sessionProvider)?.isGym ?? false;
  final go = await showSheet<VoidCallback>(
    context,
    builder: (sheet) {
      _Action action(
        IconData icon,
        Color c,
        String t,
        String s,
        VoidCallback f,
      ) => _Action(
        icon: icon,
        colour: c,
        title: t,
        text: s,
        onTap: () => Navigator.of(sheet).pop(f),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader('Quick actions'),
          PairGrid(
            children: [
              action(
                Icons.edit_note_rounded,
                Tw.emerald500,
                'Log session',
                gym ? 'For one member' : 'For everyone present',
                () => gym ? _logMember(context, ref) : logSession(context, ref),
              ),
              action(
                Icons.event_note_rounded,
                Tw.purple500,
                'Plan session',
                'Built around today',
                () => context.push(AppRoutes.planner),
              ),
              if (gym)
                action(
                  Icons.menu_book_rounded,
                  Tw.blue500,
                  'Training log',
                  'Every session so far',
                  () => context.push(AppRoutes.trainingLog),
                )
              else
                action(
                  Icons.campaign_rounded,
                  Tw.blue500,
                  'Message parents',
                  'On WhatsApp',
                  () => showBroadcast(context),
                ),
              action(
                Icons.person_add_alt_1_rounded,
                Tw.orange500,
                gym ? 'Add member' : 'Add athlete',
                'To your ${gym ? 'gym' : 'squad'}',
                () => showAddAthlete(context, ref),
              ),
            ],
          ),
        ],
      );
    },
  );
  if (context.mounted) go?.call();
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.colour,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final Color colour;
  final String title;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard.inset(
    radius: 22,
    padding: const EdgeInsets.all(16),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: colour.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, size: 24, color: colour),
        ),
        const SizedBox(height: 16),
        Text(title, style: tx(15, Tw.ink, weight: bold, height: 1.3)),
        const SizedBox(height: 2),
        Text(text, style: tx(12.5, Tw.gray500, height: 1.4)),
      ],
    ),
  );
}
