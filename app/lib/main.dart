import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'features/notifications/application/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Draw under the status and navigation bars: the aurora at the top of
  // every page is the point, and a grey system bar cuts it off.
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

  runApp(const ProviderScope(child: AthleteIQApp()));
}
