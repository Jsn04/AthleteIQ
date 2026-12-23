import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'brand_logo.dart';
import 'motion.dart';
import 'ui_kit.dart';

/// Shown while the stored session is read back. A pulsing mark rather than a
/// spinner — it is on screen for a few hundred milliseconds and should look
/// like the app starting, not like the app waiting.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Aurora(
      hero: true,
      child: const Center(child: Pulse(child: AppMark(size: 66))),
    ),
  );
}
