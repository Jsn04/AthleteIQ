import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/utils/json.dart';
import '../../../core/ui/nav.dart';
import '../../../core/ui/form.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/stage.dart';
import '../../../core/widgets/motion.dart' show stillness;
import '../../auth/application/auth_providers.dart';
import '../domain/pulse.dart';

/// Mean red and green of one camera frame. Every eighth pixel each way is
/// plenty: the pulse is in the whole picture at once.
({double red, double green}) frameColour(CameraImage image) {
  double mean(Plane p, int width, int height, int step, [int offset = 0]) {
    final gap = p.bytesPerPixel ?? 1;
    var sum = 0, n = 0;
    for (var y = 0; y < height; y += step) {
      for (var x = 0; x < width; x += step) {
        final at = y * p.bytesPerRow + x * gap + offset;
        if (at >= p.bytes.length) continue;
        sum += p.bytes[at];
        n++;
      }
    }
    return n == 0 ? 0 : sum / n;
  }

  final w = image.width, h = image.height;
  if (image.planes.length < 3) {
    // Blue, green, red, alpha.
    final p = image.planes.first;
    return (red: mean(p, w, h, 8, 2), green: mean(p, w, h, 8, 1));
  }
  // Brightness and two colour planes at half the size.
  final y = mean(image.planes[0], w, h, 8);
  final u = mean(image.planes[1], w ~/ 2, h ~/ 2, 4) - 128;
  final v = mean(image.planes[2], w ~/ 2, h ~/ 2, 4) - 128;
  return (red: y + 1.402 * v, green: y - .344 * u - .714 * v);
}

enum _Phase { intro, scanning, processing, results, error }

/// Heart rate and HRV from a fingertip on the camera.
class VitalsScreen extends ConsumerStatefulWidget {
  const VitalsScreen({super.key});

  @override
  ConsumerState<VitalsScreen> createState() => _VitalsScreenState();
}

class _VitalsScreenState extends ConsumerState<VitalsScreen>
    with WidgetsBindingObserver {
  static const _fps = 30;

  CameraController? _camera;
  final _samples = <double>[];
  final _clock = Stopwatch();
  Timer? _tick;

  var _phase = _Phase.intro;
  bool _finger = false;
  int _grace = 0;
  int _left = scanSeconds;
  double _signal = 0;
  int? _live;
  final _recent = <int>[];

  Reading? _reading;
  bool _doneBefore = false;
  bool _saving = false;
  bool _unsaved = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkToday();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The camera belongs to whichever app is in front.
    if (state == AppLifecycleState.paused && _phase == _Phase.scanning) {
      _stop();
      _fail('The scan stopped when you left the app. Try again.');
    }
  }

  Future<void> _checkToday() async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    try {
      final r = await ref
          .read(apiProvider)
          .get(
            '/vitals/today/${Uri.encodeComponent(me.athleteName)}',
            query: {'academy_id': me.academyId},
          );
      final data = r is Json && r['submitted'] == true ? r['data'] : null;
      final heart = data is Json ? data['heart_rate'] : null;
      if (heart is! num || !mounted || _phase != _Phase.intro) return;
      final hrv = data['hrv'];
      setState(() {
        _doneBefore = true;
        _reading = Reading(
          heartRate: heart.round(),
          // Zero is how the server stores "not measured".
          hrv: hrv is num && hrv > 0 ? hrv.toDouble() : null,
          quality: ((data['signal_quality'] as num?) ?? 0).toDouble(),
        );
        _phase = _Phase.results;
      });
    } on ApiException {
      // Not knowing is no reason to stop a scan.
    }
  }

  void _fail(String why) {
    if (!mounted) return;
    setState(() {
      _error = why;
      _phase = _Phase.error;
    });
  }

  Future<void> _stop() async {
    _tick?.cancel();
    _clock.stop();
    final camera = _camera;
    _camera = null;
    if (camera == null) return;
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
      await camera.setFlashMode(FlashMode.off);
    } catch (_) {
      // Closing it below puts the light out anyway.
    }
    await camera.dispose();
  }

  Future<void> _start() async {
    _samples.clear();
    _recent.clear();
    _clock.reset();
    setState(() {
      _phase = _Phase.scanning;
      _finger = false;
      _grace = 0;
      _left = scanSeconds;
      _signal = 0;
      _live = null;
      _unsaved = false;
    });
    CameraController? camera;
    try {
      final all = await availableCameras();
      camera = CameraController(
        all.firstWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
          orElse: () => all.first,
        ),
        ResolutionPreset.low,
        enableAudio: false,
        fps: _fps,
      );
      await camera.initialize();
      if (!mounted || _phase != _Phase.scanning) return await camera.dispose();
      _camera = camera;
      try {
        await camera.setFlashMode(FlashMode.torch);
      } catch (_) {
        // No light on this phone. Daylight will do, less well.
      }
      await camera.startImageStream(_onFrame);
      _clock.start();
      _tick = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => _onTick(),
      );
    } catch (_) {
      if (_camera == null) {
        unawaited(camera?.dispose().catchError((_) {}));
      } else {
        await _stop();
      }
      _fail(
        'AthleteIQ needs the camera for this. Allow it in your phone settings and try again.',
      );
    }
  }

  void _onFrame(CameraImage image) {
    if (!_clock.isRunning) return;
    final (:red, :green) = frameColour(image);
    // Only a hint on screen. Every frame is kept: the maths sorts them out.
    _grace = red > 35 && red > green ? 25 : math.max(0, _grace - 1);
    _samples.add(red);
  }

  void _onTick() {
    if (!mounted) return;
    final gone = _clock.elapsedMilliseconds / 1000;
    final n = _samples.length;
    if (n >= 10) {
      final last = _samples.sublist(math.max(0, n - 30));
      final mean = last.reduce((a, b) => a + b) / last.length;
      final spread =
          last.fold(0.0, (s, v) => s + (v - mean) * (v - mean)) / last.length;
      _signal = math.min(1, spread / 6);
    }
    // From the eighth second there is enough to show a number, which the
    // middle of the last five keeps from jumping about.
    final rate = gone > 0 ? n / gone : 0.0;
    final window = (rate * 8).round();
    if (gone > 8 && n > window && _tick!.tick % 4 == 0) {
      final beat = beatIn(_samples.sublist(n - window), rate);
      if (beat != null) {
        _recent.add(beat.rate);
        if (_recent.length > 5) _recent.removeAt(0);
        _live = median(_recent).round();
      }
    }
    setState(() {
      _finger = _grace > 0;
      _left = math.max(0, (scanSeconds - gone).ceil());
    });
    if (gone >= scanSeconds) _finish();
  }

  Future<void> _finish() async {
    final seconds = _clock.elapsedMilliseconds / 1000;
    final samples = [..._samples];
    setState(() => _phase = _Phase.processing);
    await _stop();
    if (!mounted) return;
    if (samples.length < scanSeconds * 6) {
      return _fail(
        'Not enough data captured. Keep your finger on the camera for the full scan. Press gently and stay still.',
      );
    }
    final got = readPulse(samples, samples.length / seconds);
    if (got == null) {
      return _fail(
        'Could not detect a reliable heart rate. Make sure your finger fully covers the camera and flash, stay still, and try again.',
      );
    }
    if (got.quality < .08) {
      return _fail(
        'Signal quality too low. Press your finger gently on the camera + flash, keep still for the full $scanSeconds seconds.',
      );
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _reading = got;
      _phase = _Phase.results;
    });
    await _save(got);
  }

  Future<void> _save(Reading r) async {
    final me = ref.read(sessionProvider);
    if (me == null) return;
    setState(() {
      _saving = true;
      _unsaved = false;
    });
    try {
      await ref
          .read(apiProvider)
          .post(
            '/vitals',
            {
              'athlete_name': me.athleteName,
              'heart_rate': r.heartRate,
              'hrv': r.hrv ?? 0,
              'signal_quality': r.quality,
            },
            query: {'academy_id': me.academyId},
          );
    } on ApiException {
      _unsaved = true;
    }
    if (mounted) setState(() => _saving = false);
  }

  void _checkIn() => context.pushReplacement(AppRoutes.checkIn);

  @override
  Widget build(BuildContext context) {
    final (body, bottom) = switch (_phase) {
      _Phase.intro => (
        _intro(),
        AppButton(
          'Start scan',
          icon: Icons.play_arrow_rounded,
          onTap: () {
            if (requireAccess(ref)) _start();
          },
          fill: Tw.rose600,
          wide: true,
        ),
      ),
      _Phase.scanning => (_scanning(), null),
      _Phase.processing => (_processing(), null),
      _Phase.results => (
        _results(_reading!),
        AppButton(
          'Go to check-in',
          onTap: _checkIn,
          fill: Tw.indigo600,
          wide: true,
        ),
      ),
      _Phase.error => (
        _failed(),
        AppButton(
          'Try again',
          onTap: () => setState(() => _phase = _Phase.intro),
          fill: Tw.rose600,
          wide: true,
        ),
      ),
    };
    return AppPage(
      title: 'Vitals',
      pacer: false,
      bottom: bottom == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: bottom,
              ),
            ),
      children: [
        AnimatedSwitcher(
          duration: Duration(milliseconds: stillness(context) ? 0 : 320),
          child: Column(
            key: ValueKey(_phase),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: body,
          ),
        ),
      ],
    );
  }

  Widget _headline(String title, String text, {Color? ink}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: tx(22, Colors.white, weight: bold, tracking: tight, height: 1.3),
      ),
      const SizedBox(height: 6),
      Text(
        text,
        textAlign: TextAlign.center,
        style: tx(14.5, ink ?? Stage.muted, height: 1.5),
      ),
    ],
  );

  Widget _stage(List<Widget> children) => Stage(
    light: const Color(0xFFFB7185),
    centre: const Offset(.5, .32),
    padding: const EdgeInsets.fromLTRB(22, 36, 22, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  List<Widget> _intro() => [
    _stage([
      const Center(
        child: _Rings(
          beating: true,
          child: Icon(Icons.favorite_rounded, size: 50, color: Tw.rose500),
        ),
      ),
      const SizedBox(height: 28),
      _headline(
        'Your pulse in $scanSeconds seconds',
        'Resting heart rate and recovery, read by the back camera.',
      ),
    ]),
    const SizedBox(height: 12),
    AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        children: [
          for (final (i, (icon, title, text)) in const [
            (
              Icons.touch_app_outlined,
              'Cover the camera and flash',
              'Rest one fingertip over both, gently.',
            ),
            (
              Icons.front_hand_outlined,
              'Hold still',
              'Keep it there for the full $scanSeconds seconds.',
            ),
            (
              Icons.monitor_heart_outlined,
              'Read your numbers',
              'They sit beside your check-in.',
            ),
          ].indexed) ...[
            if (i > 0) Divider(height: 1, color: Tw.gray700),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Icon(icon, size: 24, color: Tw.rose400),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: tx(15, Tw.ink, weight: semibold)),
                        Text(text, style: tx(13.5, Tw.gray500, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  ];

  List<Widget> _scanning() => [
    _stage([
      Center(
        child: _Rings(
          beating: _finger,
          child: _finger && _live != null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('$_live', style: score(58, Colors.white)),
                    Text('bpm', style: tx(13, Stage.muted, weight: semibold)),
                  ],
                )
              : Icon(
                  _finger ? Icons.favorite_rounded : Icons.fingerprint_rounded,
                  size: 50,
                  color: _finger ? Tw.rose500 : Stage.faint,
                ),
        ),
      ),
      const SizedBox(height: 28),
      _headline(
        _finger ? 'Reading your pulse' : 'Cover the camera',
        _finger
            ? 'Keep still and press gently.'
            : 'Rest a fingertip over the back camera and flash.',
        ink: _finger ? null : const Color(0xFFFBBF24),
      ),
      const SizedBox(height: 24),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: 1 - _left / scanSeconds),
          duration: const Duration(seconds: 1),
          builder: (_, v, _) => LinearProgressIndicator(
            value: v,
            minHeight: 8,
            color: Tw.rose500,
            backgroundColor: Stage.track,
          ),
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Text(
              '$_left seconds left',
              style: tx(14, Colors.white, weight: semibold),
            ),
          ),
          Semantics(
            label: 'Signal ${(_signal * 100).round()} percent',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 5; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 6,
                    height: 7.0 + i * 3,
                    margin: const EdgeInsets.only(left: 4),
                    decoration: BoxDecoration(
                      color: _finger && _signal >= (i + 1) / 5
                          ? Tw.emerald500
                          : Stage.track,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ]),
  ];

  List<Widget> _processing() => [
    _stage([
      const SizedBox(height: 40),
      const Center(child: Spinner(colour: Tw.rose500, size: 64)),
      const SizedBox(height: 36),
      _headline('Working it out', 'Looking for each beat in the scan.'),
      const SizedBox(height: 40),
    ]),
  ];

  List<Widget> _results(Reading r) {
    final heart = r.heartRate;
    final (zone, zoneInk) = heart < 50
        ? ('Athletic', Tw.blue400)
        : heart < 60
        ? ('Low normal', Tw.cyan400)
        : heart <= 100
        ? ('Normal', Tw.emerald400)
        : heart <= 120
        ? ('Raised', Tw.amber400)
        : ('High', Tw.rose400);
    final (rest, restInk) = switch (r.hrv) {
      null => ('Not measured', Tw.gray500),
      >= 50 => ('Excellent recovery', Tw.emerald400),
      >= 30 => ('Good recovery', Tw.blue400),
      >= 20 => ('Moderate', Tw.amber400),
      _ => ('Low, you may be tired', Tw.rose400),
    };
    final (quality, qualityInk) = r.quality >= .8
        ? ('Excellent', Tw.emerald400)
        : r.quality >= .6
        ? ('Good', Tw.blue400)
        : r.quality >= .4
        ? ('Fair', Tw.amber400)
        : ('Low', Tw.rose400);
    final sure = r.accuracy;
    return [
      _stage([
        Center(
          child: Dial(
            // 40 to 180 beats fill the ring.
            value: (heart - 40) / 1.4,
            colour: const Color(0xFFFB7185),
            size: 188,
            stroke: 13,
            track: Stage.track,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Figure(heart, style: score(76, Colors.white)),
                Text('bpm', style: tx(14, Stage.muted, weight: semibold)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        _headline(
          _doneBefore ? "Today's reading" : 'Scan complete',
          _doneBefore
              ? 'You have already done this today.'
              : _unsaved
              ? 'This reading has not been saved yet.'
              : _saving
              ? 'Saving to your profile'
              : 'Saved. Your coach can see it.',
          ink: _unsaved ? const Color(0xFFFBBF24) : null,
        ),
      ]),
      const SizedBox(height: 12),
      if (_unsaved) ...[
        AppButton(
          'Save again',
          onTap: () => _save(r),
          busy: _saving,
          fill: Tw.rose600,
          wide: true,
        ),
        const SizedBox(height: 12),
      ],
      PairGrid(
        children: [
          StatCard(
            label: 'Heart rate',
            value: heart,
            colour: zoneInk,
            sub: zone,
          ),
          StatCard(
            label: 'HRV, in ms',
            value: r.hrv?.toString().replaceFirst(RegExp(r'\.0$'), '') ?? '–',
            colour: restInk,
            sub: rest,
            info: r.hrv == null
                ? 'Hold a little steadier next time and it should come through.'
                : 'The small differences between beats. Higher usually means better rested.',
          ),
        ],
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _meter('Signal', quality, r.quality, qualityInk),
            if (sure != null) ...[
              const SizedBox(height: 18),
              _meter(
                'Estimated accuracy',
                '$sure%',
                sure / 100,
                sure >= 80
                    ? Tw.emerald400
                    : sure >= 60
                    ? Tw.blue400
                    : sure >= 45
                    ? Tw.amber400
                    : Tw.rose400,
              ),
            ],
            const SizedBox(height: 14),
            Text(
              '${(sure ?? 100) < 60 ? 'Try again somewhere darker with steady pressure for a better reading. ' : ''}A phone camera is a guide, not a medical device.',
              style: tx(13, Tw.gray500, height: 1.5),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _meter(String label, String word, double value, Color ink) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: Text(label, style: tx(14, Tw.gray400))),
          Text(word, style: tx(14, ink, weight: semibold)),
        ],
      ),
      const SizedBox(height: 8),
      GrowBar(value: value, colour: ink),
    ],
  );

  List<Widget> _failed() => [
    _stage([
      const Center(
        child: Icon(
          Icons.heart_broken_outlined,
          size: 60,
          color: Color(0xFFFBBF24),
        ),
      ),
      const SizedBox(height: 22),
      _headline("That one didn't work", _error),
    ]),
    const SizedBox(height: 12),
    AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Label('For a good scan', size: 12),
          const SizedBox(height: 4),
          for (final tip in const [
            'Cover the lens and the flash completely',
            'Press gently, too hard stops the blood',
            'Stay still, and rest your hand on something',
            'Keep out of bright sunlight',
          ])
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_rounded, size: 19, color: Tw.emerald400),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(tip, style: tx(14, Tw.gray300, height: 1.4)),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    QuietButton('Skip to check-in', onTap: _checkIn),
  ];
}

/// Two rings that spread out from the number while a finger is there.
class _Rings extends StatefulWidget {
  const _Rings({required this.beating, required this.child});

  final bool beating;
  final Widget child;

  @override
  State<_Rings> createState() => _RingsState();
}

class _RingsState extends State<_Rings> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  void _sync() {
    final go = widget.beating && !stillness(context);
    if (go && !_c.isAnimating) _c.repeat();
    if (!go) _c.reset();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Rings old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _ring(double inset, double late, Color colour) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) {
      final t = Curves.easeOut.transform(
        (((_c.value - late) % 1) / .75).clamp(0, 1),
      );
      return Positioned.fill(
        child: Padding(
          padding: EdgeInsets.all(inset),
          child: Transform.scale(
            scale: _c.isAnimating ? 1 + t : 1,
            child: Opacity(
              opacity: _c.isAnimating ? 1 - t : 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.beating ? colour : Stage.track,
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 160,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        _ring(0, 0, Tw.rose500),
        _ring(8, .2, const Color(0xFFFB7185)),
        Positioned.fill(
          child: Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.beating
                  ? Tw.rose500.withValues(alpha: .16)
                  : const Color(0x14FFFFFF),
              border: Border.all(
                color: widget.beating
                    ? Tw.rose500.withValues(alpha: .5)
                    : Stage.track,
                width: 2,
              ),
            ),
            child: widget.child,
          ),
        ),
      ],
    ),
  );
}
