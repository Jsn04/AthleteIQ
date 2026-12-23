import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants/app_config.dart';
import 'core/network/offline_banner.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/academy/presentation/upgrade_modal.dart';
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
            // With home under it, so Back leads somewhere.
            onOpenCheckin: () {
              final router = ref.read(routerProvider)..go(AppRoutes.home);
              router.push(AppRoutes.checkIn);
            },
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
      // Dark only, like the website, so it does not follow the phone.
      theme: appTheme(),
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
              child: AccessGate(
                page: rootKey,
                coach: () => ref.read(sessionProvider)?.isCoach ?? false,
                child: Stack(children: [?child, const OfflineBanner()]),
              ),
            ),
          ),
        );
      },
    );
  }
}
