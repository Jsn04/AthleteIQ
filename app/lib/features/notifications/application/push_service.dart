import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../firebase_options.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/data/session.dart';

class PushTarget {
  const PushTarget(this.type, [this.athleteName = '']);
  final String type;
  final String athleteName;

  static PushTarget? from(Map data) {
    final type = data['type'] as String? ?? 'checkin';
    final name = data['athlete_name'] as String? ?? '';
    if (type == 'checkin') return const PushTarget('checkin');
    if ((type == 'risk' || type == 'message') && name.isNotEmpty) {
      return PushTarget(type, name);
    }
    return null;
  }

  Map<String, String> toJson() => {'type': type, 'athlete_name': athleteName};
}

/// The destination is resolved only after the saved session has loaded.
String? locationForPush(PushTarget target, Session? session) {
  if (target.type == 'checkin' && session?.isAthlete == true) {
    return AppRoutes.checkIn;
  }
  if (session?.isCoach != true) return null;
  return switch (target.type) {
    'risk' => AppRoutes.athlete(target.athleteName),
    'message' => AppRoutes.thread(target.athleteName),
    _ => null,
  };
}

class PushService {
  PushService(this._api);
  final ApiClient _api;
  final _local = FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<RemoteMessage>? _opened;
  String? _token;
  int _generation = 0;
  Future<void> _pending = Future.value();

  static const channels = [
    AndroidNotificationChannel(
      'checkin_reminder',
      'Check-in reminders',
      importance: Importance.high,
    ),
    AndroidNotificationChannel(
      'athlete_alerts',
      'Athlete alerts',
      importance: Importance.high,
    ),
    AndroidNotificationChannel(
      'coach_messages',
      'Messages',
      importance: Importance.high,
    ),
  ];

  static Future<void> initFirebase() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  Future<void> start({required void Function(PushTarget) onOpen}) async {
    try {
      await FirebaseMessaging.instance.requestPermission();
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (response) {
          try {
            final target = PushTarget.from(
              jsonDecode(response.payload ?? '{}') as Map,
            );
            if (target != null) onOpen(target);
          } catch (_) {}
        },
      );
      final android = _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      for (final channel in channels) {
        await android?.createNotificationChannel(channel);
      }
      await _foreground?.cancel();
      await _opened?.cancel();
      _foreground = FirebaseMessaging.onMessage.listen(_showForeground);
      _opened = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final target = PushTarget.from(message.data);
        if (target != null) onOpen(target);
      });
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        final target = PushTarget.from(initial.data);
        if (target != null) onOpen(target);
      }
      final localLaunch = await _local.getNotificationAppLaunchDetails();
      if (localLaunch?.didNotificationLaunchApp == true) {
        final target = PushTarget.from(
          jsonDecode(localLaunch?.notificationResponse?.payload ?? '{}') as Map,
        );
        if (target != null) onOpen(target);
      }
    } catch (_) {}
  }

  void _showForeground(RemoteMessage message) {
    final n = message.notification;
    final target = PushTarget.from(message.data);
    if (n == null || target == null) return;
    final channel =
        channels[target.type == 'risk'
            ? 1
            : target.type == 'message'
            ? 2
            : 0];
    _local.show(
      id: message.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: jsonEncode(target.toJson()),
    );
  }

  Future<void> register(Session session) async {
    final generation = ++_generation;
    await _refresh?.cancel();
    try {
      void enqueue(String token) {
        if (generation != _generation) return;
        _token = token;
        _pending = _pending.then((_) async {
          if (generation != _generation) return;
          try {
            await _api.post(
              '/devices',
              {
                'token': token,
                'athlete_name': session.isCoach
                    ? (session.coachName.isEmpty ? 'Coach' : session.coachName)
                    : session.athleteName,
                'role': session.isCoach ? 'coach' : 'athlete',
                'coachSport': session.coachSport,
                'platform': 'mobile',
              },
              query: {'academy_id': session.academyId},
            );
          } catch (_) {}
        });
      }

      // The backend sends to FCM registration tokens.
      // ignore: deprecated_member_use
      _refresh = FirebaseMessaging.instance.onTokenRefresh.listen(enqueue);
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) enqueue(token);
      await _pending;
    } catch (_) {}
  }

  Future<void> unregister() async {
    ++_generation;
    await _refresh?.cancel();
    _refresh = null;
    await _pending;
    final token = _token;
    _token = null;
    if (token != null) {
      try {
        await _api.post('/devices/remove', {'token': token});
      } catch (_) {}
    }
  }

  void dispose() {
    _refresh?.cancel();
    _foreground?.cancel();
    _opened?.cancel();
  }
}

final pushServiceProvider = Provider((ref) {
  final service = PushService(ref.watch(apiProvider));
  ref.onDispose(service.dispose);
  return service;
});

final pushRegistrationProvider = FutureProvider<void>((ref) async {
  final session = ref.watch(sessionProvider);
  final service = ref.read(pushServiceProvider);
  if (session == null || (!session.isAthlete && !session.isCoach)) {
    await service.unregister();
    return;
  }
  await service.register(session);
});
