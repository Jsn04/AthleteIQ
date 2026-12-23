import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The app mark: a rounded indigo square with a bolt, the same shape as the
/// website's header logo.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 44, this.glow = true});

  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Brand.indigo, Brand.indigoDeep],
      ),
      borderRadius: BorderRadius.circular(size * 0.29),
      boxShadow: glow
          ? [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.45),
                blurRadius: size * 0.5,
                offset: Offset(0, size * 0.18),
              ),
            ]
          : null,
    ),
    child: Icon(Icons.bolt_rounded, color: Colors.white, size: size * 0.58),
  );
}

/// Mark plus wordmark, for the login screen and the profile page.
class AppLockup extends StatelessWidget {
  const AppLockup({super.key, this.size = 44, this.subtitle});

  final double size;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppMark(size: size),
      SizedBox(width: size * 0.3),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('ATHLETEIQ', style: AppType.display(size * 0.62)),
          if (subtitle != null)
            Text(
              subtitle!.toUpperCase(),
              style: AppType.eyebrow(size: size * 0.2),
            ),
        ],
      ),
    ],
  );
}
