import 'package:material_ui/material_ui.dart';

import '../web/web_kit.dart';
import 'motion.dart';

/// On screen for the moment it takes to read back who is signed in.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: Tw.gray900,
    body: Center(child: Pulse(child: WebLogo(height: 56))),
  );
}
