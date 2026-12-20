import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants/app_config.dart';
import 'core/network/offline_banner.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/application/auth_providers.dart';
import 'features/checkin/application/checkin_providers.dart';
import 'features/notifications/application/push_service.dart';

class AthleteIQApp extends ConsumerStatefulWidget {
  const AthleteIQApp({super.key});

  @override
  ConsumerState<AthleteIQApp> createState() => _AthleteIQAppState();
}

class _AthleteIQAppState extends ConsumerState<AthleteIQApp> {
  @override
  void initState() {
    super.initState();
    // Read the stored session back, then let push wire itself up.
    ref.read(bootProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(pushServiceProvider)
          .start(
            onOpenCheckin: () => ref.read(routerProvider).go(AppRoutes.checkIn),
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Side effects that belong to the whole app, not to one screen: anything
    // queued offline goes out, and the phone tells the backend where it is.
    ref.watch(flushQueueProvider);
    ref.watch(pushRegistrationProvider);

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      // AthleteIQ is a dark product, like the website. There is no light
      // palette to fall back to, so the theme does not follow the system.
      theme: AppTheme.dark(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
          child: MediaQuery(
            // Respect the phone's text size, within what the layouts handle.
            data: mq.copyWith(
              textScaler: mq.textScaler.clamp(
                minScaleFactor: 0.9,
                maxScaleFactor: 1.4,
              ),
            ),
            // Tapping outside a field closes the keyboard.
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: Stack(children: [?child, const OfflineBanner()]),
            ),
          ),
        );
      },
    );
  }
}
