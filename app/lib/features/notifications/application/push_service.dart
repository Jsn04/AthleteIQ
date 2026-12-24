import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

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
  // Their conversation opens over home; see the app's onOpen.
  if (target.type == 'message' && session?.isAthlete == true) {
    return AppRoutes.home;
  }
  if (session?.isCoach != true) return null;
  return switch (target.type) {
    'risk' => AppRoutes.athlete(target.athleteName),
    'message' => AppRoutes.thread(target.athleteName),
    _ => null,
  };
}

/// Whether alerts can reach this phone.
class PushState {
  const PushState({this.allowed, this.registered = false});

  /// Whether the phone lets the app show notifications. Null when it
  /// couldn't be read, and then nobody is nagged about it.
  final bool? allowed;

  /// Whether the server knows where to send them.
  final bool registered;

  bool get on => allowed == true && registered;
}

class PushStatus extends Notifier<PushState> {
  @override
  PushState build() => const PushState();

  void allowed(bool? yes) =>
      state = PushState(allowed: yes, registered: state.registered);
  void registered(bool yes) =>
      state = PushState(allowed: state.allowed, registered: yes);
}

final pushStatusProvider = NotifierProvider<PushStatus, PushState>(
  PushStatus.new,
);

class PushService {
  PushService(this._api, {this.onRegistered});
  final ApiClient _api;

  /// Told whether the server has this phone's address.
  final void Function(bool)? onRegistered;
  final _local = FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<RemoteMessage>? _opened;
  String? _token;
  Session? _session;
  bool _registered = false;
  Timer? _again;
  int _tries = 0;
  int _generation = 0;
  Future<void> _pending = Future.value();
  final _started = Completer<void>();
  Future<void> _reminding = Future.value();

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
      // Permission is asked separately, once it has been explained.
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
      if (!_started.isCompleted) _started.complete();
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

  /// Reminders have ids of their own, one for each day.
  static const _firstReminder = 70000;
  static int reminderId(DateTime day) =>
      _firstReminder +
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
          Duration.millisecondsPerDay %
          10000;

  /// Sets the check-in reminders to exactly these, and nothing else.
  Future<void> remind(List<DateTime> times) =>
      _reminding = _reminding.then((_) async {
        try {
          await _started.future;
          for (final p in await _local.pendingNotificationRequests()) {
            if (p.id >= _firstReminder && p.id < _firstReminder + 10000) {
              await _local.cancel(id: p.id);
            }
          }
          for (final t in times) {
            await _local.zonedSchedule(
              id: reminderId(t),
              title: 'Time to check in',
              body: 'Four quick questions, so your coach knows how you are.',
              // The moment itself, so the phone's time zone needs no names.
              scheduledDate: tz.TZDateTime.from(t, tz.UTC),
              notificationDetails: NotificationDetails(
                android: AndroidNotificationDetails(
                  channels[0].id,
                  channels[0].name,
                  importance: Importance.high,
                  priority: Priority.high,
                ),
              ),
              // Up to an hour late, but it needs no extra permission.
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              payload: jsonEncode(const PushTarget('checkin').toJson()),
            );
          }
        } catch (_) {}
      });

  /// Today's has been answered, even if the server doesn't know yet.
  Future<void> answeredToday() => _reminding = _reminding.then((_) async {
    try {
      await _started.future;
      await _local.cancel(id: reminderId(DateTime.now()));
    } catch (_) {}
  });

  /// Null when this phone can't say.
  Future<bool?> hasPermission() async {
    try {
      return _allows(
        await FirebaseMessaging.instance.getNotificationSettings(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Shows Android's own question, unless it has been turned down for good.
  Future<bool> requestPermission() async {
    try {
      return _allows(await FirebaseMessaging.instance.requestPermission());
    } catch (_) {
      return false;
    }
  }

  static bool _allows(NotificationSettings s) =>
      s.authorizationStatus == AuthorizationStatus.authorized ||
      s.authorizationStatus == AuthorizationStatus.provisional;

  static const _phone = MethodChannel('athleteiq/phone');

  /// The app's own page of notification settings on the phone.
  Future<bool> openSettings() async {
    try {
      await _phone.invokeMethod<void>('notificationSettings');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> register(Session session) {
    _session = session;
    _tries = 0;
    return _connect(session);
  }

  /// Registers again if the last try didn't get through: the phone was
  /// offline, or the server was asleep.
  Future<void> retry() async {
    final session = _session;
    if (session == null || _registered) return;
    _tries = 0;
    await _connect(session);
  }

  void _settle(bool registered) {
    _registered = registered;
    onRegistered?.call(registered);
    _again?.cancel();
    // Without Firebase there is nothing to wait for.
    if (registered || Firebase.apps.isEmpty || _tries >= 5) return;
    _tries++;
    _again = Timer(Duration(seconds: 15 * _tries), () {
      final session = _session;
      if (session != null && !_registered) _connect(session);
    });
  }

  Future<void> _connect(Session session) async {
    final generation = ++_generation;
    _again?.cancel();
    await _refresh?.cancel();
    try {
      void enqueue(String token) {
        if (generation != _generation) return;
        _token = token;
        _pending = _pending.then((_) async {
          if (generation != _generation) return;
          var ok = true;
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
          } catch (_) {
            ok = false;
          }
          if (generation == _generation) _settle(ok);
        });
      }

      // The backend sends to FCM registration tokens.
      // ignore: deprecated_member_use
      _refresh = FirebaseMessaging.instance.onTokenRefresh.listen(enqueue);
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        enqueue(token);
      } else if (generation == _generation) {
        _settle(false);
      }
      await _pending;
    } catch (_) {
      if (generation == _generation) _settle(false);
    }
  }

  Future<void> unregister() async {
    final generation = ++_generation;
    _session = null;
    _again?.cancel();
    await _refresh?.cancel();
    await _pending;
    // Somebody has signed in meanwhile, and this phone is theirs now.
    if (generation != _generation) return;
    _refresh = null;
    _registered = false;
    onRegistered?.call(false);
    final token = _token;
    _token = null;
    if (token != null) {
      try {
        await _api.post('/devices/remove', {'token': token});
      } catch (_) {}
    }
  }

  void dispose() {
    _again?.cancel();
    _refresh?.cancel();
    _foreground?.cancel();
    _opened?.cancel();
  }
}

final pushServiceProvider = Provider((ref) {
  final service = PushService(
    ref.watch(apiProvider),
    onRegistered: (yes) {
      if (ref.mounted) ref.read(pushStatusProvider.notifier).registered(yes);
    },
  );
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

/// Reads the phone's answer again, and finishes a registration that failed.
Future<void> refreshPush(WidgetRef ref) async {
  final service = ref.read(pushServiceProvider);
  final status = ref.read(pushStatusProvider.notifier);
  unawaited(service.retry());
  status.allowed(await service.hasPermission());
}
