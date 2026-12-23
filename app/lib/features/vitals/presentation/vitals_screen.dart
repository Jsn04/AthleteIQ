import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/controls.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/application/auth_providers.dart';

/// Resting heart rate and HRV from the phone's camera.
///
/// A finger over the lens with the torch on turns the camera into a crude
/// pulse oximeter: blood volume changes with each beat, so the average
/// brightness of the frame rises and falls at the pulse rate. We average
/// each frame, band-pass the series to the plausible human range and take
/// the strongest frequency.
///
/// It is not a medical device and the screen says so. It is useful because
/// it is the one objective number in a product otherwise built on self-report
/// — and when it disagrees with the self-report, that is worth knowing.
class VitalsScreen extends ConsumerStatefulWidget {
  const VitalsScreen({super.key});

  @override
  ConsumerState<VitalsScreen> createState() => _VitalsScreenState();
}

class _VitalsScreenState extends ConsumerState<VitalsScreen> {
  static const _seconds = 30;

  CameraController? _camera;
  final _samples = <double>[];
  final _times = <int>[];
  Timer? _ticker;

  bool _starting = false;
  bool _running = false;
  int _left = _seconds;
  String? _error;

  int? _bpm;
  int? _hrv;
  int _quality = 0;
  bool _saving = false;

  @override
  void dispose() {
    _ticker?.cancel();
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _error = null;
      _bpm = null;
      _hrv = null;
      _samples.clear();
      _times.clear();
    });
    try {
      final cameras = await availableCameras();
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.low,
        enableAudio: false,
      );
      await controller.initialize();
      try {
        await controller.setFlashMode(FlashMode.torch);
      } catch (_) {
        // Some devices refuse the torch; the reading is noisier but works
        // in daylight.
      }
      _camera = controller;
      await controller.startImageStream(_onFrame);

      setState(() {
        _starting = false;
        _running = true;
        _left = _seconds;
      });
      HapticFeedback.mediumImpact();

      _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_left <= 1) {
          t.cancel();
          _finish();
        } else {
          setState(() => _left--);
        }
      });
    } catch (e) {
      setState(() {
        _starting = false;
        _error =
            'Could not open the camera. Allow camera access and try again.';
      });
    }
  }

  /// Mean brightness of the red plane. Averaging a subsample is plenty — the
  /// signal is a whole-frame brightness change, and touching every pixel at
  /// 30fps would drop frames on a cheap phone.
  void _onFrame(CameraImage image) {
    final plane = image.planes.first;
    final bytes = plane.bytes;
    var sum = 0;
    var n = 0;
    for (var i = 0; i < bytes.length; i += 17) {
      sum += bytes[i];
      n++;
    }
    if (n == 0) return;
    _samples.add(sum / n);
    _times.add(DateTime.now().millisecondsSinceEpoch);
  }

  Future<void> _finish() async {
    await _camera?.stopImageStream();
    try {
      await _camera?.setFlashMode(FlashMode.off);
    } catch (_) {}
    await _camera?.dispose();
    _camera = null;

    final result = _analyse();
    setState(() {
      _running = false;
      _bpm = result.bpm;
      _hrv = result.hrv;
      _quality = result.quality;
      if (result.bpm == null) {
        _error =
            'Could not read a pulse. Cover the lens and the flash completely '
            'with one fingertip, hold still, and try again.';
      }
    });
    HapticFeedback.mediumImpact();
  }

  ({int? bpm, int? hrv, int quality}) _analyse() {
    if (_samples.length < 120) return (bpm: null, hrv: null, quality: 0);

    // Drop the first second: the torch and exposure are still settling.
    final raw = _samples.sublist(30);
    final times = _times.sublist(30);
    final seconds = (times.last - times.first) / 1000.0;
    if (seconds < 8) return (bpm: null, hrv: null, quality: 0);
    final fps = raw.length / seconds;

    // Detrend with a moving average, which also kills the slow drift from a
    // finger warming up against the lens.
    final window = (fps / 2).round().clamp(3, 60);
    final detrended = <double>[];
    for (var i = 0; i < raw.length; i++) {
      final from = math.max(0, i - window);
      final to = math.min(raw.length, i + window + 1);
      var sum = 0.0;
      for (var j = from; j < to; j++) {
        sum += raw[j];
      }
      detrended.add(raw[i] - sum / (to - from));
    }

    // A flat trace means the lens was not covered.
    final amplitude = detrended.reduce(math.max) - detrended.reduce(math.min);
    if (amplitude < 0.4) return (bpm: null, hrv: null, quality: 0);

    // Goertzel over the plausible range beats writing an FFT: we only care
    // about 40–180 bpm, which is a few dozen bins.
    var bestPower = 0.0;
    var bestBpm = 0.0;
    for (var bpm = 40.0; bpm <= 180.0; bpm += 0.5) {
      final power = _goertzel(detrended, bpm / 60.0, fps);
      if (power > bestPower) {
        bestPower = power;
        bestBpm = bpm;
      }
    }
    if (bestBpm == 0) return (bpm: null, hrv: null, quality: 0);

    // Beat-to-beat intervals, for RMSSD.
    final peaks = _peaks(detrended, fps, bestBpm);
    final rr = <double>[];
    for (var i = 1; i < peaks.length; i++) {
      rr.add((peaks[i] - peaks[i - 1]) / fps * 1000);
    }
    int? hrv;
    if (rr.length >= 4) {
      var sum = 0.0;
      for (var i = 1; i < rr.length; i++) {
        final d = rr[i] - rr[i - 1];
        sum += d * d;
      }
      hrv = math.sqrt(sum / (rr.length - 1)).round().clamp(1, 300);
    }

    // Quality: how much of the signal sits at the chosen frequency, plus
    // whether we found a sensible number of beats.
    final expected = bestBpm / 60 * seconds;
    final agreement = peaks.isEmpty
        ? 0.0
        : 1 - ((peaks.length - expected).abs() / expected).clamp(0, 1);
    final quality = (agreement * 100).round().clamp(0, 100);

    return (bpm: bestBpm.round(), hrv: hrv, quality: quality);
  }

  /// Power of one frequency in the series.
  static double _goertzel(List<double> x, double freq, double fps) {
    final k = 2 * math.cos(2 * math.pi * freq / fps);
    var s1 = 0.0, s2 = 0.0;
    for (final v in x) {
      final s = v + k * s1 - s2;
      s2 = s1;
      s1 = s;
    }
    return s1 * s1 + s2 * s2 - k * s1 * s2;
  }

  /// Local maxima at least two-thirds of a beat apart.
  static List<int> _peaks(List<double> x, double fps, double bpm) {
    final minGap = (fps * 60 / bpm * 0.66).round().clamp(2, 1000);
    final mean = x.reduce((a, b) => a + b) / x.length;
    final peaks = <int>[];
    for (var i = 1; i < x.length - 1; i++) {
      if (x[i] <= mean) continue;
      if (x[i] < x[i - 1] || x[i] < x[i + 1]) continue;
      if (peaks.isNotEmpty && i - peaks.last < minGap) {
        if (x[i] > x[peaks.last]) peaks[peaks.length - 1] = i;
        continue;
      }
      peaks.add(i);
    }
    return peaks;
  }

  Future<void> _save() async {
    final session = ref.read(sessionProvider);
    if (session == null || _bpm == null || _hrv == null) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(apiProvider)
          .post(
            '/vitals',
            {
              'athlete_name': session.athleteName,
              'heart_rate': _bpm,
              'hrv': _hrv,
              'signal_quality': _quality,
            },
            query: {'academy_id': session.academyId},
          );
      if (mounted) showToast(context, 'Saved for today.');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);

    return AppScaffold(
      header: const AppHeader(
        title: 'Vitals scan',
        eyebrow: 'Camera pulse',
        back: true,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
        children: [
          AppSurface(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
            child: Column(
              children: [
                if (_running)
                  _Scanning(left: _left, total: _seconds)
                else if (_bpm != null)
                  _Result(bpm: _bpm!, hrv: _hrv, quality: _quality)
                else
                  _Idle(),
                const SizedBox(height: 22),
                if (_error != null) ...[
                  NoticeBox(message: _error!),
                  const SizedBox(height: 14),
                ],
                if (!_running)
                  PrimaryButton(
                    label: _bpm == null ? 'Start the scan' : 'Scan again',
                    busy: _starting,
                    onTap: _start,
                  ),
                if (_bpm != null && _hrv != null) ...[
                  const SizedBox(height: 10),
                  GhostButton(
                    label: _saving ? 'Saving…' : 'Save to my record',
                    icon: Icons.save_rounded,
                    onTap: session?.athleteName.isEmpty ?? true ? null : _save,
                  ),
                ],
              ],
            ),
          ),
          const SectionTitle('How to hold it'),
          AppSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final line in const [
                  'Cover the rear lens and the flash with one fingertip.',
                  'Press lightly — hard enough to seal out light, not hard '
                      'enough to cut off blood flow.',
                  'Sit still and breathe normally for thirty seconds.',
                  'Take it at the same time each day, ideally before training.',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.circle,
                          size: 6,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(line, style: AppType.body(13))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          NoticeBox(
            icon: Icons.info_outline_rounded,
            color: AppColors.warning,
            message:
                'This is a training aid, not a medical device. It should not '
                'be used to diagnose anything, and a reading that worries you '
                'belongs with a doctor, not an app.',
          ),
        ],
      ),
    );
  }
}

class _Idle extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 108,
        height: 108,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primarySoft,
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
        ),
        child: Icon(
          Icons.monitor_heart_rounded,
          size: 46,
          color: AppColors.primaryDark,
        ),
      ),
      const SizedBox(height: 18),
      Text('RESTING PULSE', style: AppType.display(24)),
      const SizedBox(height: 6),
      Text(
        'Thirty seconds, one finger over the camera.',
        textAlign: TextAlign.center,
        style: AppType.body(13.5),
      ),
    ],
  );
}

class _Scanning extends StatelessWidget {
  const _Scanning({required this.left, required this.total});

  final int left;
  final int total;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        width: 132,
        height: 132,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 132,
              height: 132,
              child: CircularProgressIndicator(
                value: (total - left) / total,
                strokeWidth: 8,
                color: AppColors.danger,
                backgroundColor: AppColors.outline,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$left', style: AppType.numeral(44)),
                Text('seconds', style: AppType.eyebrow(size: 10)),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      Text('KEEP STILL', style: AppType.display(22)),
      const SizedBox(height: 6),
      Text('Finger over the lens and the flash.', style: AppType.body(13.5)),
    ],
  );
}

class _Result extends StatelessWidget {
  const _Result({required this.bpm, required this.hrv, required this.quality});

  final int bpm;
  final int? hrv;
  final int quality;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text('$bpm', style: AppType.numeral(72, color: AppColors.danger)),
          const SizedBox(width: 8),
          Text('bpm', style: AppType.eyebrow(size: 13)),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Column(
            children: [
              Text(
                hrv == null ? '—' : '$hrv',
                style: AppType.numeral(28, color: AppColors.sleep),
              ),
              Text('HRV (MS)', style: AppType.eyebrow(size: 9.5)),
            ],
          ),
          Column(
            children: [
              Text(
                '$quality%',
                style: AppType.numeral(28, color: AppColors.forScore(quality)),
              ),
              Text('Signal', style: AppType.eyebrow(size: 9.5)),
            ],
          ),
        ],
      ),
      if (quality < 50) ...[
        const SizedBox(height: 14),
        Text(
          'Weak signal — treat this reading as rough and take it again.',
          textAlign: TextAlign.center,
          style: AppType.body(12.5, color: AppColors.warning),
        ),
      ],
    ],
  );
}
