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
import '../../../core/web/nav.dart';
import '../../../core/web/web_form.dart';
import '../../../core/web/web_kit.dart';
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

/// Heart rate and HRV from a fingertip on the camera: `/vitals`.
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
        'Camera access denied. Please allow camera permission and try again.',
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
    final body = switch (_phase) {
      _Phase.intro => _intro(),
      _Phase.scanning => _scanning(),
      _Phase.processing => _processing(),
      _Phase.results => _results(_reading!),
      _Phase.error => _failed(),
    };
    final size = MediaQuery.sizeOf(context);
    final inset = MediaQuery.viewPaddingOf(context);
    return WebPage(
      pacer: _phase != _Phase.scanning,
      children: [
        ConstrainedBox(
          key: ValueKey(_phase),
          constraints: BoxConstraints(
            minHeight: math.max(0, size.height - inset.vertical - 32 - 76),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 384),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: body,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _centred(String text, TextStyle style) =>
      Text(text, textAlign: TextAlign.center, style: style);

  Widget _outline(String label, VoidCallback onTap, {double size = 12}) =>
      WebButton(
        label,
        onTap: onTap,
        border: Tw.gray700,
        colour: size > 12 ? Tw.gray400 : Tw.gray500,
        size: size,
        wide: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
      );

  List<Widget> _intro() => [
    Center(
      child: Container(
        width: 80,
        height: 80,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Tw.rose500.withValues(alpha: .1),
          border: Border.all(color: Tw.rose500.withValues(alpha: .2)),
        ),
        child: Text('❤️', style: tx(36, Colors.white)),
      ),
    ),
    const SizedBox(height: 24),
    _centred('Vitals Scan', tx(24, Colors.white, weight: black)),
    const SizedBox(height: 8),
    _centred(
      'Measure your heart rate & recovery in just $scanSeconds seconds',
      tx(14, Tw.gray500),
    ),
    const SizedBox(height: 32),
    WebCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Label('How it works', size: 12, colour: Tw.gray400),
          for (final (icon, text) in const [
            (
              '👆',
              'Place your fingertip gently over the rear camera and flash',
            ),
            (
              '📷',
              'Hold still for $scanSeconds seconds — the camera reads your pulse through your skin',
            ),
            ('📊', 'Get your Heart Rate + HRV (recovery score) instantly'),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(icon, style: tx(18, Colors.white)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      text,
                      style: tx(14, Colors.white, weight: bold),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
    const SizedBox(height: 24),
    WebButton(
      'Start Scan',
      onTap: () {
        if (requireAccess(ref)) _start();
      },
      fill: Tw.rose600,
      size: 18,
      weight: black,
      wide: true,
      padding: const EdgeInsets.symmetric(vertical: 16),
    ),
    const SizedBox(height: 16),
    Row(
      children: [
        Expanded(child: _outline('← Check-in', _checkIn)),
        const SizedBox(width: 8),
        Expanded(child: _outline('Dashboard', () => goHome(context))),
      ],
    ),
  ];

  List<Widget> _scanning() => [
    Center(
      child: _Rings(
        beating: _finger,
        child: _finger && _live != null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('$_live', style: tx(36, Tw.rose400, weight: black)),
                  Text(
                    'BPM',
                    style: tx(
                      10,
                      Tw.rose400.withValues(alpha: .6),
                      weight: bold,
                    ),
                  ),
                ],
              )
            : Center(
                child: _centred(
                  _finger ? 'Detecting...' : 'Place finger',
                  tx(12, Tw.gray500, weight: bold),
                ),
              ),
      ),
    ),
    const SizedBox(height: 32),
    Center(
      child: Tag(
        _finger ? '●  Finger detected — scanning' : '●  Place finger on camera',
        colour: _finger ? Tw.emerald400 : Tw.amber400,
        size: 12,
        weight: black,
        tracking: wider,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    ),
    const SizedBox(height: 16),
    Center(
      child: Text.rich(
        TextSpan(
          text: '$_left',
          children: [TextSpan(text: 's', style: tx(18, Tw.gray500))],
        ),
        style: tx(48, Colors.white, weight: black),
      ),
    ),
    const SizedBox(height: 4),
    ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: 1 - _left / scanSeconds),
        duration: const Duration(seconds: 1),
        builder: (_, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: 8,
          color: Tw.rose500,
          backgroundColor: Tw.gray800,
        ),
      ),
    ),
    const SizedBox(height: 16),
    SizedBox(
      height: 20,
      child: !_finger
          ? null
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('SIGNAL', style: tx(10, Tw.gray500, weight: bold)),
                const SizedBox(width: 8),
                for (var i = 0; i < 5; i++)
                  Container(
                    width: 8,
                    height: 8.0 + i * 3,
                    margin: const EdgeInsets.only(right: 2),
                    decoration: BoxDecoration(
                      color: _signal >= (i + 1) / 5
                          ? Tw.emerald400
                          : Tw.gray700,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
    ),
    const SizedBox(height: 24),
    _centred('Keep your finger still and press gently', tx(12, Tw.gray500)),
  ];

  List<Widget> _processing() => [
    const Center(child: Spinner(colour: Tw.rose500, size: 64)),
    const SizedBox(height: 24),
    _centred('Analyzing Signal', tx(20, Colors.white, weight: black)),
    const SizedBox(height: 8),
    _centred(
      'Processing ${_samples.length} data points...',
      tx(14, Tw.gray500),
    ),
  ];

  Widget _measure({
    required String label,
    String? aside,
    required String word,
    required Color wordColour,
    required String value,
    required String unit,
    required Color colour,
    String? note,
  }) => WebCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: label.toUpperCase(),
                  children: [
                    if (aside != null)
                      TextSpan(
                        text: ' $aside',
                        style: tx(9, Tw.gray500, weight: bold),
                      ),
                  ],
                ),
                style: tx(10, Tw.gray500, weight: black, tracking: widest),
              ),
            ),
            Tag(
              word,
              colour: wordColour,
              fill: Tw.gray900,
              border: Tw.gray700,
              radius: 8,
              weight: black,
              tracking: wider,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            text: value,
            children: [
              TextSpan(
                text: '  $unit',
                style: tx(14, Tw.gray500, weight: bold),
              ),
            ],
          ),
          style: tx(48, colour, weight: black),
        ),
        if (note != null) ...[
          const SizedBox(height: 8),
          Text(note, style: tx(10, Tw.gray500)),
        ],
      ],
    ),
  );

  List<Widget> _results(Reading r) {
    final heart = r.heartRate;
    final (zone, zoneInk) = heart < 50
        ? ('Athletic', Tw.blue400)
        : heart < 60
        ? ('Low Normal', Tw.cyan400)
        : heart <= 100
        ? ('Normal', Tw.emerald400)
        : heart <= 120
        ? ('Elevated', Tw.amber400)
        : ('High', Tw.rose400);
    final (rest, restInk) = switch (r.hrv) {
      null => ('—', Tw.gray500),
      >= 50 => ('Excellent Recovery', Tw.emerald400),
      >= 30 => ('Good Recovery', Tw.blue400),
      >= 20 => ('Moderate', Tw.amber400),
      _ => ('Low — Fatigued', Tw.rose400),
    };
    final (quality, qualityInk) = r.quality >= .8
        ? ('Excellent', Tw.emerald400)
        : r.quality >= .6
        ? ('Good', Tw.blue400)
        : r.quality >= .4
        ? ('Fair', Tw.amber400)
        : ('Low', Tw.rose400);
    return [
      _centred('✅', tx(36, Colors.white)),
      const SizedBox(height: 12),
      _centred(
        _doneBefore ? "Today's Vitals" : 'Scan Complete',
        tx(24, Colors.white, weight: black),
      ),
      const SizedBox(height: 4),
      _centred(
        _doneBefore
            ? 'Already submitted today'
            : _unsaved
            ? 'This reading has not been saved yet'
            : _saving
            ? 'Saving to your profile...'
            : 'Your vitals have been recorded',
        tx(12, _unsaved ? Tw.amber400 : Tw.gray500),
      ),
      const SizedBox(height: 24),
      _measure(
        label: 'Heart Rate',
        word: zone,
        wordColour: zoneInk,
        value: '$heart',
        unit: 'BPM',
        colour: Tw.rose400,
      ),
      const SizedBox(height: 12),
      _measure(
        label: 'HRV',
        aside: '(Recovery Index)',
        word: rest,
        wordColour: restInk,
        value: r.hrv?.toString().replaceFirst(RegExp(r'\.0$'), '') ?? '—',
        unit: r.hrv == null ? '' : 'ms',
        colour: Tw.indigo400,
        note: r.hrv == null
            ? 'HRV could not be measured this scan. Try holding steadier next time.'
            : 'Higher HRV = better recovery. Tracks how ready your body is for training.',
      ),
      const SizedBox(height: 12),
      if (r.accuracy case final sure?) ...[
        _accuracy(sure),
        const SizedBox(height: 12),
      ],
      WebCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(child: Label('Signal Quality')),
                Text(
                  '$quality (${(r.quality * 100).round()}%)',
                  style: tx(14, qualityInk, weight: black),
                ),
              ],
            ),
            const SizedBox(height: 8),
            GrowBar(
              value: r.quality,
              colour: r.quality >= .8
                  ? Tw.emerald500
                  : r.quality >= .6
                  ? Tw.blue500
                  : Tw.amber500,
              track: Tw.gray700,
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      if (_unsaved) ...[
        WebButton(
          'Save again',
          onTap: () => _save(r),
          busy: _saving,
          fill: Tw.rose600,
          size: 14,
          weight: black,
          wide: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        const SizedBox(height: 8),
      ],
      Row(
        children: [
          Expanded(
            flex: 3,
            child: WebButton(
              'Continue to Check-in →',
              onTap: _checkIn,
              fill: Tw.blue600,
              size: 14,
              weight: black,
              wide: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: _outline('Dashboard', () => goHome(context), size: 14),
          ),
        ],
      ),
    ];
  }

  Widget _accuracy(int sure) {
    final (word, ink, fill) = sure >= 80
        ? ('High', Tw.emerald400, Tw.emerald500)
        : sure >= 60
        ? ('Moderate', Tw.blue400, Tw.blue500)
        : sure >= 45
        ? ('Fair', Tw.amber400, Tw.amber500)
        : ('Low', Tw.rose400, Tw.rose500);
    return WebCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Label('Estimated Accuracy')),
              Text(word, style: tx(14, ink, weight: black)),
            ],
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              text: '$sure',
              children: [
                TextSpan(
                  text: '  %',
                  style: tx(14, Tw.gray500, weight: bold),
                ),
              ],
            ),
            style: tx(36, ink, weight: black),
          ),
          const SizedBox(height: 8),
          GrowBar(
            value: sure / 100,
            colour: fill,
            track: Tw.gray700,
            height: 8,
          ),
          const SizedBox(height: 8),
          Text(
            'Based on signal strength, data quality, and scan completeness.${sure < 60 ? ' Try again in a darker environment with steady finger pressure.' : ''}',
            style: tx(10, Tw.gray500),
          ),
        ],
      ),
    );
  }

  List<Widget> _failed() => [
    _centred('⚠️', tx(36, Colors.white)),
    const SizedBox(height: 16),
    _centred('Scan Failed', tx(20, Colors.white, weight: black)),
    const SizedBox(height: 8),
    _centred(_error, tx(14, Tw.gray400, height: relaxed)),
    const SizedBox(height: 24),
    WebCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Label('Tips for a good scan', size: 12),
          const SizedBox(height: 4),
          for (final tip in const [
            'Cover both the camera lens AND flash completely',
            'Press gently — too hard blocks blood flow',
            'Stay completely still during the scan',
            'Avoid scanning in bright sunlight',
          ])
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('✓', style: tx(12, Tw.emerald400)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tip, style: tx(12, Tw.gray400))),
                ],
              ),
            ),
        ],
      ),
    ),
    const SizedBox(height: 24),
    WebButton(
      'Try Again',
      onTap: () => setState(() => _phase = _Phase.intro),
      fill: Tw.rose600,
      size: 14,
      weight: black,
      wide: true,
      padding: const EdgeInsets.symmetric(vertical: 16),
    ),
    const SizedBox(height: 12),
    WebButton(
      'Skip and go to Check-in',
      onTap: _checkIn,
      colour: Tw.gray500,
      wide: true,
      padding: const EdgeInsets.symmetric(vertical: 12),
    ),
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
                    color: widget.beating ? colour : Tw.gray700,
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
        _ring(8, .2, Tw.rose400),
        Positioned.fill(
          child: Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.beating
                  ? Tw.rose500.withValues(alpha: .2)
                  : Tw.gray800,
              border: Border.all(
                color: widget.beating
                    ? Tw.rose500.withValues(alpha: .5)
                    : Tw.gray700,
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
