import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_config.dart';
import '../../../../core/theme/appearance.dart';
import '../../../../core/ui/form.dart';
import '../../../../core/ui/kit.dart';
import '../../../../core/ui/live_motion.dart';
import '../../../../core/ui/nav.dart';
import '../../../auth/application/auth_providers.dart';

/// Dark, light, or the phone's own choice.
class AppearanceCard extends ConsumerWidget {
  const AppearanceCard({super.key});

  static const _modes = [ThemeMode.light, ThemeMode.dark, ThemeMode.system];

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 9),
        child: Text('Appearance', style: tx(13, Tw.gray500, weight: semibold)),
      ),
      AppCard(
        padding: const EdgeInsets.all(12),
        child: GlideBar(
          options: const ['Light', 'Dark', 'Phone'],
          icons: const [
            Icons.light_mode_rounded,
            Icons.dark_mode_rounded,
            Icons.phone_android_rounded,
          ],
          picked: _modes.indexOf(ref.watch(appearanceProvider)),
          onPick: (i) {
            HapticFeedback.selectionClick();
            ref.read(appearanceProvider.notifier).set(_modes[i]);
          },
        ),
      ),
    ],
  );
}

/// The legal pages, and the way out.
class HelpAndLogout extends ConsumerWidget {
  const HelpAndLogout({super.key});

  Future<void> _open(String page) => launchUrl(
    Uri.parse('${AppConfig.siteUrl}/$page'),
    mode: LaunchMode.inAppBrowserView,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final academy = ref.watch(sessionProvider)?.academyName ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Group(
          title: 'Help and legal',
          children: [
            RowTile(
              'Contact us',
              icon: Icons.mail_outline_rounded,
              onTap: () => _open('contact'),
            ),
            RowTile(
              'Privacy',
              icon: Icons.shield_outlined,
              onTap: () => _open('privacy'),
            ),
            RowTile(
              'Terms',
              icon: Icons.description_outlined,
              onTap: () => _open('terms'),
            ),
          ],
        ),
        const Gap(22),
        Group(
          children: [
            RowTile(
              'Log out',
              icon: Icons.logout_rounded,
              danger: true,
              onTap: () async {
                final yes = await sure(
                  context,
                  title: 'Log out?',
                  text:
                      '${academy.isEmpty ? 'The academy' : academy} stays signed in on this phone, so somebody else can use it.',
                  yes: 'Log out',
                  danger: true,
                );
                if (yes) await logout(ref);
              },
            ),
          ],
        ),
      ],
    );
  }
}
