import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/offline_banner.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/appearance.dart';
import 'core/ui/tw.dart';
import 'features/academy/presentation/upgrade_modal.dart';
import 'features/auth/application/auth_providers.dart';
import 'features/checkin/application/checkin_providers.dart';
import 'features/messages/presentation/chat_panel.dart';
import 'features/notifications/application/checkin_reminder.dart';
import 'features/notifications/application/push_service.dart';

class AthleteIQApp extends ConsumerStatefulWidget {
  const AthleteIQApp({super.key});

  @override
  ConsumerState<AthleteIQApp> createState() => _AthleteIQAppState();
}

class _AthleteIQAppState extends ConsumerState<AthleteIQApp> {
  late final AppLifecycleListener _awake;

  @override
  void dispose() {
    _awake.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Coming back may be from the phone's settings, or to a better signal.
    _awake = AppLifecycleListener(onResume: () => refreshPush(ref));
    // Read the stored session back, then let push wire itself up.
    ref.read(bootProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(pushServiceProvider)
          .start(
            // With home under it, so Back leads somewhere.
            onOpen: (target) async {
              await ref.read(bootProvider.future);
              if (!mounted) return;
              final me = ref.read(sessionProvider);
              final destination = locationForPush(target, me);
              if (destination == null) return;
              final router = ref.read(routerProvider);
              if (destination == AppRoutes.checkIn) {
                router.go(AppRoutes.home);
                router.push(destination);
              } else {
                router.go(destination);
              }
              if (target.type != 'message' || me?.isAthlete != true) return;
              await WidgetsBinding.instance.endOfFrame;
              final over = rootKey.currentContext;
              if (over != null && over.mounted) {
                await showChat(over, me!.athleteName);
              }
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
    ref.watch(checkinReminderProvider);
    ref.listen(reachabilityProvider, (_, online) {
      if (online) ref.read(pushServiceProvider).retry();
    });

    // The look is settled here, before anything below reads a colour.
    final brightness = switch (ref.watch(appearanceProvider)) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    if (brightness != Look.on.brightness) {
      Look.use(brightness);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) rebuildAll(this.context as Element);
      });
    }
    final icons = Look.isDark ? Brightness.light : Brightness.dark;

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: appTheme(Look.on),
      themeAnimationDuration: Duration.zero,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: icons,
            statusBarBrightness: Look.on.brightness,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: icons,
            systemNavigationBarContrastEnforced: false,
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
