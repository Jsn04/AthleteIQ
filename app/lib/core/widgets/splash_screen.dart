import 'package:material_ui/material_ui.dart';

import '../ui/kit.dart';

/// On screen for the moment it takes to read back who is signed in.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Tw.gray900,
    body: const Center(child: AppLogo(size: 88, stacked: true)),
  );
}
