import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/single_flight.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/ui_kit.dart';
import '../application/auth_providers.dart';
import '../data/session.dart';
import '../domain/coach_access.dart';
import 'widgets/password_sheet.dart';

/// Who is holding the phone. The academy password was the real gate; this
/// only decides which half of the app opens.
///
/// An athlete still has to prove which athlete they are — the backend checks
/// their password and sends back their name, so the squad list never has to
/// be downloaded onto a phone that has not earned it.
class RoleScreen extends ConsumerStatefulWidget {
  const RoleScreen({super.key});

  @override
  ConsumerState<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends ConsumerState<RoleScreen> {
  /// A second tap while the sheet is still opening would push a second
  /// sheet on top of the first: two drag handles, one over the other.
  final _sheet = SingleFlight();

  Future<void> _ask(Future<void> Function() sheet) => _sheet.run(sheet);

  /// The athlete's password, checked by the server, which sends back the
  /// name so the squad list never has to be downloaded onto this phone.
  Future<void> _askAthlete() => _ask(() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    ({String name, String sport})? who;
    final ok = await showPasswordSheet(
      context,
      title: 'Enter your password',
      helper: 'Your coach gives you this password.',
      hint: 'first name + initial + 123',
      verify: (password) async {
        try {
          who = await ref
              .read(authRepositoryProvider)
              .athleteLogin(password: password, academyId: session.academyId);
          return null;
        } on ApiException catch (e) {
          HapticFeedback.heavyImpact();
          return e.isMissing
              ? 'Athlete sign-in is not live on the server yet. Ask your coach.'
              : e.message;
        }
      },
    );
    final found = who;
    if (!ok || found == null || !mounted) return;
    await ref
        .read(sessionProvider.notifier)
        .setRole(
          Session.roleAthlete,
          athleteName: found.name,
          sport: found.sport,
        );
  });

  /// The coach side is behind a password too, as on the website. Without it
  /// anyone holding a signed-in phone could open the squad.
  Future<void> _askCoach() => _ask(() async {
    final ok = await showPasswordSheet(
      context,
      title: 'Enter the coach password',
      helper: 'Only the coach or admin has this password.',
      verify: (password) async => CoachAccess.allows(password)
          ? null
          : 'That is not the coach password.',
    );
    if (!ok || !mounted) return;
    await ref.read(sessionProvider.notifier).setRole(Session.roleCoach);
  });

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (session == null) return const SizedBox.shrink();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Aurora(
        hero: true,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 30),
            children: [
              Row(
                children: [
                  const AppMark(size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.academyName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.display(20),
                        ),
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: AppColors.success,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text('Signed in', style: AppType.body(12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  GlassIconButton(
                    icon: Icons.logout_rounded,
                    tooltip: 'Sign out',
                    onTap: () async {
                      final yes = await confirm(
                        context,
                        title: 'Sign out?',
                        message:
                            'You will need the academy password to sign '
                            'back in to ${session.academyName}.',
                        confirmLabel: 'Sign out',
                        destructive: true,
                      );
                      if (yes) {
                        await ref.read(sessionProvider.notifier).signOut();
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 34),
              Text('Who is this?', style: AppType.display(32)),
              const SizedBox(height: 6),
              Text(
                'Pick once. The app remembers on this phone.',
                style: AppType.body(13.5),
              ),
              const SizedBox(height: 24),
              FadeSlideIn(
                child: _RoleCard(
                  title: session.isGym ? "I'm a trainer" : "I'm the coach",
                  note: session.isGym
                      ? 'Floor view, attendance, training logs and member risk.'
                      : 'Squad dashboard, session logging, injury risk and reports.',
                  icon: Icons.groups_rounded,
                  primary: true,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _askCoach();
                  },
                ),
              ),
              const SizedBox(height: 12),
              FadeSlideIn(
                index: 1,
                child: _RoleCard(
                  title: session.isGym ? "I'm a member" : "I'm an athlete",
                  note: 'Daily check-in, your readiness, your weekly report.',
                  icon: Icons.person_rounded,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _askAthlete();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.title,
    required this.note,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String title;
  final String note;
  final IconData icon;
  final VoidCallback onTap;

  /// The coach card. Most people holding this phone are the coach, so it
  /// gets the warmer border and a little indigo under it.
  final bool primary;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      boxShadow: primary
          ? [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.22),
                blurRadius: 28,
                spreadRadius: -6,
                offset: const Offset(0, 8),
              ),
            ]
          : const [],
    ),
    child: AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      borderColor: primary ? AppColors.primary.withValues(alpha: 0.45) : null,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.4),
              ),
            ),
            child: Icon(icon, color: AppColors.primaryDark, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppType.body(
                    17,
                    weight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(note, style: AppType.body(12.5, height: 1.35)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
        ],
      ),
    ),
  );
}
