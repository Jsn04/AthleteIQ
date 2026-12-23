import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/theme/appearance.dart';
import 'features/notifications/application/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Draw under the status and navigation bars: a page's own
  // colour should reach the edges of the phone.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  try {
    await PushService.initFirebase();
  } catch (_) {
    // Reminders are a nice-to-have. The app must start without them.
  }

  final look = await Appearance.stored();
  runApp(
    ProviderScope(
      overrides: [appearanceProvider.overrideWith(() => Appearance(look))],
      child: const AthleteIQApp(),
    ),
  );
}
