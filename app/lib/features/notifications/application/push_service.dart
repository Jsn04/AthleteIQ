import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../firebase_options.dart';
import '../../auth/application/auth_providers.dart';

/// Daily check-in reminders.
///
/// An academy that goes quiet usually does so with no prompt of any kind. A
/// notification is the cheapest thing standing between an athlete and a
/// missed day, so every failure in here is swallowed: no push is bad, but a
/// crash on launch because of push is worse.
class PushService {
  PushService(this._api);

  final ApiClient _api;

  static const _channel = AndroidNotificationChannel(
    'checkin_reminder',
    'Check-in reminders',
    description: 'A daily nudge to answer your four questions.',
    importance: Importance.high,
  );

  final _local = FlutterLocalNotificationsPlugin();

  static Future<void> initFirebase() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  /// Asks permission, prepares the channel, wires the handlers. Safe to call
  /// more than once.
  Future<void> start({required void Function() onOpenCheckin}) async {
    try {
      await FirebaseMessaging.instance.requestPermission();

      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (_) => onOpenCheckin(),
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);

      // Android does not show an FCM notification while the app is open, so
      // we draw it ourselves — otherwise an athlete looking at the app sees
      // nothing at reminder time.
      FirebaseMessaging.onMessage.listen(_showForeground);
      FirebaseMessaging.onMessageOpenedApp.listen((_) => onOpenCheckin());

      final opened = await FirebaseMessaging.instance.getInitialMessage();
      if (opened != null) onOpenCheckin();
    } catch (_) {
      // No notifications this session. The app still works.
    }
  }

  void _showForeground(RemoteMessage message) {
    final n = message.notification;
    if (n == null) return;
    _local.show(
      id: n.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  /// Tells the backend where to reach this athlete. Called after sign-in and
  /// whenever FCM rotates the token, which it does on its own schedule.
  Future<void> register({
    required String academyId,
    required String athleteName,
  }) async {
    try {
      FirebaseMessaging.instance.onRegistered.listen(
        (token) => _send(token, academyId, athleteName),
      );
      await FirebaseMessaging.instance.register();
    } catch (_) {
      // Best effort; a missing token only costs a reminder.
    }
  }

  Future<void> _send(String token, String academyId, String athleteName) async {
    try {
      await _api.post(
        '/devices',
        {'token': token, 'athlete_name': athleteName, 'platform': 'mobile'},
        query: {'academy_id': academyId},
      );
    } catch (_) {}
  }

  Future<void> unregister() async {
    try {
      FirebaseMessaging.instance.onUnregistered.listen(
        (token) => _api.post('/devices/remove', {'token': token}),
      );
      await FirebaseMessaging.instance.unregister();
    } catch (_) {}
  }
}

final pushServiceProvider = Provider(
  (ref) => PushService(ref.watch(apiProvider)),
);

/// Registers this phone with the backend whenever an athlete is signed in.
final pushRegistrationProvider = FutureProvider<void>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null || !session.isAthlete) return;
  await ref
      .read(pushServiceProvider)
      .register(academyId: session.academyId, athleteName: session.athleteName);
});
