import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/ui_kit.dart';

/// The pages a store listing has to link to. The full text lives on the
/// website and is the same document for both — duplicating it in the app
/// would mean two versions drifting apart, and the one in the APK would be
/// whichever was true at release.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  static const _pages = [
    ('Terms of use', 'terms', Icons.gavel_rounded),
    ('Privacy policy', 'privacy', Icons.lock_rounded),
    ('Refunds', 'refund', Icons.receipt_long_rounded),
    ('Contact us', 'contact', Icons.mail_rounded),
  ];

  /// One tone per page, so the four rows read as four things.
  static const _tints = [
    Brand.indigoLight,
    Brand.teal,
    Brand.sky,
    Brand.violet,
  ];

  @override
  Widget build(BuildContext context) => AppScaffold(
    header: const AppHeader(
      title: 'Legal',
      eyebrow: 'The small print',
      back: true,
    ),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
      children: [
        Text(
          'These open on athleteiqhq.com so there is only ever one version.',
          style: AppType.body(13.5),
        ),
        const SizedBox(height: 18),
        GroupedSection(
          children: [
            for (final p in _pages)
              ListRow(
                icon: p.$3,
                iconColour: _tints[_pages.indexOf(p) % _tints.length],
                title: p.$1,
                trailing: Icon(
                  Icons.open_in_new_rounded,
                  size: 17,
                  color: AppColors.inkFaint,
                ),
                onTap: () => launchUrl(
                  Uri.parse('${AppConfig.siteUrl}/${p.$2}'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        GhostButton(
          label: 'Open the website',
          icon: Icons.language_rounded,
          onTap: () => launchUrl(
            Uri.parse(AppConfig.siteUrl),
            mode: LaunchMode.externalApplication,
          ),
        ),
      ],
    ),
  );
}
