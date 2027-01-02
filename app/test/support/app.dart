import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athleteiq/features/auth/data/session.dart';
import 'package:athleteiq/features/notifications/application/push_service.dart';
import 'package:athleteiq/app.dart';
import 'package:athleteiq/core/network/api_client.dart';
import 'package:athleteiq/core/router/app_router.dart';
import 'package:athleteiq/core/theme/appearance.dart';

import 'fake_api.dart';

/// The real fonts, so that text is as wide in a test as it is on a phone.
Future<void> loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<ByteData> file(String path) async =>
      ByteData.sublistView(File(path).readAsBytesSync());
  final inter = FontLoader('Inter');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    inter.addFont(file('assets/fonts/Inter-$w.ttf'));
  }
  await inter.load();
  await (FontLoader(
    'Bebas',
  )..addFont(file('assets/fonts/BebasNeue-Regular.ttf'))).load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

/// What the phone has stored for somebody already signed in.
Map<String, Object> signedIn(String role, {bool gym = false}) => {
  'academy_id': 'a1',
  'academy_name': 'Test Academy',
  'academy_type': gym ? 'gym' : 'sport',
  'plan': 'paid',
  'role': role,
  'coach_name': 'Jinesh',
  'session_time': '17:00-19:00',
  'asked_coach_name': true,
  'academy_pass': 'gate',
  if (role != 'none') 'pass': 'mine',
  if (role != 'coach' && role != 'none') 'athlete_name': 'Bilal Khan',
  if (role != 'coach' && role != 'none') 'sport': 'Skating',
};

/// A phone whose answers about notifications a test decides.
class FakePush extends PushService {
  FakePush({this.allowed = false, this.says = true, this.connects = true})
    : super(ApiClient());

  bool allowed;

  /// What somebody answers when Android asks.
  bool says;
  bool connects;
  int asked = 0;
  int settings = 0;
  List<DateTime>? reminders;
  int answered = 0;
  late PushStatus status;

  @override
  Future<void> start({required void Function(PushTarget) onOpen}) async {}
  @override
  Future<bool?> hasPermission() async => allowed;
  @override
  Future<bool> requestPermission() async {
    asked++;
    return allowed = says;
  }

  @override
  Future<bool> openSettings() async {
    settings++;
    return true;
  }

  @override
  Future<void> remind(List<DateTime> times) async => reminders = times;
  @override
  Future<void> answeredToday() async => answered++;

  @override
  Future<void> register(Session session) => retry();
  @override
  Future<void> retry() async {
    await Future<void>.delayed(Duration.zero);
    status.registered(connects);
  }

  @override
  Future<void> unregister() async {}
}

final _picture = GlobalKey();

/// The whole app, opened on a phone of [size] with [stored] in its settings.
Future<GoRouter> openApp(
  WidgetTester tester, {
  required FakeApi api,
  Map<String, Object> stored = const {},
  ThemeMode look = ThemeMode.dark,
  Size size = const Size(360, 740),
  double text = 1,
  bool still = false,
  FakePush? push,
}) async {
  SharedPreferences.setMockInitialValues(stored);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity'),
    (call) async => ['wifi'],
  );
  tester.binding.defaultBinaryMessenger.setMockStreamHandler(
    const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
    MockStreamHandler.inline(onListen: (_, events) => events.success(['wifi'])),
  );
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(top: 28, bottom: 20)
    ..viewPadding = const FakeViewPadding(top: 28, bottom: 20);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  if (still) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
  }
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final box = ProviderContainer(
    overrides: [
      appearanceProvider.overrideWith(() => Appearance(look)),
      apiProvider.overrideWith((ref) => ApiClient(client: api.client)),
      if (push != null)
        pushServiceProvider.overrideWith((ref) {
          push.status = ref.read(pushStatusProvider.notifier);
          return push;
        }),
    ],
  );
  addTearDown(box.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: box,
      child: RepaintBoundary(key: _picture, child: const AthleteIQApp()),
    ),
  );
  await play(tester);
  return box.read(routerProvider);
}

/// Lets time pass. Some motion never ends, so pumpAndSettle would not return.
Future<void> play(WidgetTester tester, [int frames = 40]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// Takes the app down, and gives anything it left running a chance to end.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(minutes: 2));
}

/// Saves what is on screen when SHOTS names a folder, for looking over.
Future<void> shot(WidgetTester tester, String name) async {
  final folder = Platform.environment['SHOTS'];
  if (folder == null) return;
  final box =
      _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await box.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$folder/$name.png').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}
