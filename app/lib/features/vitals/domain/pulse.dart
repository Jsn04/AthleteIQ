import 'dart:math' as math;

/// Heart rate from the brightness of a fingertip held over the camera.
///
/// Blood volume rises and falls with each beat, and so does the red in the
/// picture. This is the website's own arithmetic (`VitalsScan.jsx`), step for
/// step, so one athlete gets one answer whichever screen they use. Change
/// both together.

const scanSeconds = 15;

class Reading {
  const Reading({
    required this.heartRate,
    this.hrv,
    required this.quality,
    this.accuracy,
  });

  final int heartRate;

  /// Milliseconds, or null when the beats were not clear enough to time.
  final double? hrv;

  /// 0 to 1.
  final double quality;

  /// 30 to 99, or null for a reading taken earlier today.
  final int? accuracy;
}

typedef Beat = ({int rate, double quality, double snr});

/// Size of each frequency in [signal], padded to a power of two.
({List<double> mag, int n}) _spectrum(List<double> signal) {
  var n = 1;
  while (n < signal.length) {
    n <<= 1;
  }
  final re = List<double>.filled(n, 0), im = List<double>.filled(n, 0);
  re.setAll(0, signal);

  var j = 0;
  for (var i = 0; i < n; i++) {
    if (i < j) {
      final t = re[i];
      re[i] = re[j];
      re[j] = t;
    }
    var m = n >> 1;
    while (m >= 1 && j >= m) {
      j -= m;
      m >>= 1;
    }
    j += m;
  }
  for (var size = 2; size <= n; size <<= 1) {
    final half = size >> 1;
    final angle = -2 * math.pi / size;
    final wr = math.cos(angle), wi = math.sin(angle);
    for (var i = 0; i < n; i += size) {
      var cr = 1.0, ci = 0.0;
      for (var a = i; a < i + half; a++) {
        final b = a + half;
        final tr = cr * re[b] - ci * im[b], ti = cr * im[b] + ci * re[b];
        re[b] = re[a] - tr;
        im[b] = im[a] - ti;
        re[a] += tr;
        im[a] += ti;
        final next = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = next;
      }
    }
  }
  return (
    mag: [
      for (var i = 0; i < n >> 1; i++) math.sqrt(re[i] * re[i] + im[i] * im[i]),
    ],
    n: n,
  );
}

/// The strongest pulse in one stretch of signal, or null if there is none.
Beat? beatIn(List<double> signal, double rate) {
  final len = signal.length;
  if (len < 3) return null;
  final slope = (signal.last - signal.first) / (len - 1);
  final (:mag, :n) = _spectrum([
    for (var i = 0; i < len; i++)
      (signal[i] - (signal.first + slope * i)) *
          (.5 - .5 * math.cos(2 * math.pi * i / (len - 1))),
  ]);

  final step = rate / n;
  final low = (.75 / step).ceil(), high = (3.33 / step).floor();
  if (low >= high || high >= mag.length) return null;

  var at = -1;
  for (var i = low + 1; i < high; i++) {
    if (mag[i] > mag[i - 1] &&
        mag[i] > mag[i + 1] &&
        (at < 0 || mag[i] > mag[at])) {
      at = i;
    }
  }
  if (at < 0 || mag[at] < 1e-6) return null;

  // The second bump in each beat can make half the true rate look strongest.
  final bpm = at * step * 60;
  if (bpm < 75 && at * 2 <= high) {
    var twice = at * 2, best = 0.0;
    for (
      var i = math.max(low, at * 2 - 3);
      i <= math.min(high, at * 2 + 3);
      i++
    ) {
      if (mag[i] > best) {
        best = mag[i];
        twice = i;
      }
    }
    if (best > mag[at] * (bpm < 55 ? .2 : .6)) at = twice;
  }

  // Between two bins, to better than a beat a minute.
  var exact = at.toDouble();
  if (at > 0 && at < mag.length - 1) {
    final bend = mag[at - 1] - 2 * mag[at] + mag[at + 1];
    if (bend.abs() >= 1e-10) exact += .5 * (mag[at - 1] - mag[at + 1]) / bend;
  }
  final heart = (exact * step * 60).round();
  if (heart < 45 || heart > 200) return null;

  var sum = 0.0;
  for (var i = low; i <= high; i++) {
    sum += mag[i];
  }
  final snr = sum > 0 ? mag[at] / (sum / (high - low + 1)) : 0.0;
  return (rate: heart, quality: ((snr - 1.2) / 4).clamp(0.0, 1.0), snr: snr);
}

/// The middle answer of many overlapping eight-second windows, so one shaky
/// second does not decide it.
Beat? _steadyBeat(List<double> signal, double rate) {
  final window = (rate * 8).round(), step = (rate * 2).round();
  if (signal.length < window) return beatIn(signal, rate);
  final all = <Beat>[
    for (var s = 0; s + window <= signal.length; s += step)
      ?beatIn(signal.sublist(s, s + window), rate),
  ];
  if (all.isEmpty) return beatIn(signal, rate);
  final middle = median([for (final b in all) b.rate]).round();
  final near = all.where((b) => (b.rate - middle).abs() <= 10).toList();
  double mean(double Function(Beat) of) =>
      near.fold(0.0, (s, b) => s + of(b)) / near.length;
  return (
    rate: middle,
    quality: mean((b) => b.quality),
    snr: mean((b) => b.snr),
  );
}

num median(List<num> values) => ([...values]..sort())[values.length ~/ 2];

/// Where each beat falls, told roughly how far apart to expect them.
List<int> _peaks(List<double> signal, double rate, int heart) {
  final len = signal.length;
  final around = (rate * 1.5).round(), reach = (rate * 2).round();
  final flat = List<double>.generate(len, (i) {
    final from = math.max(0, i - around), to = math.min(len, i + around + 1);
    var sum = 0.0;
    for (var k = from; k < to; k++) {
      sum += signal[k];
    }
    return signal[i] - sum / (to - from);
  });
  final apart = (60 / heart * rate * .6).round();
  final found = <int>[];
  var last = -apart;
  for (var i = 2; i < len - 2; i++) {
    if (flat[i] <= flat[i - 1] || flat[i] <= flat[i + 1]) continue;
    if (i - last < apart) continue;
    var top = 0.0;
    for (var k = math.max(0, i - reach); k < math.min(len, i + reach); k++) {
      top = math.max(top, flat[k].abs());
    }
    if (flat[i] <= top * .25) continue;
    found.add(i);
    last = i;
  }
  return found;
}

/// RMSSD: how much one beat's length differs from the next, in milliseconds.
/// Capped at 150, the most a healthy heart does.
double? _hrv(List<double> gaps) {
  if (gaps.length < 3) return null;
  final middle = median(gaps);
  final good = [
    for (final g in gaps)
      if ((g - middle).abs() / middle <= .35) g,
  ];
  if (good.length < 3) return null;
  var sum = 0.0;
  for (var i = 1; i < good.length; i++) {
    sum += math.pow(good[i] - good[i - 1], 2);
  }
  final v = math.min(150, math.sqrt(sum / (good.length - 1)));
  return (v * 10).round() / 10;
}

/// Everything one scan can tell, or null if no pulse was found. A bad start
/// or end gets one more try without it.
Reading? readPulse(List<double> samples, double rate) {
  final whole = _pass(samples, rate);
  if (whole != null) return whole;
  final middle = samples.sublist(
    (samples.length * .2).floor(),
    (samples.length * .8).floor(),
  );
  return middle.length < rate * 3 ? null : _pass(middle, rate);
}

Reading? _pass(List<double> samples, double rate) {
  final beat = _steadyBeat(samples, rate);
  if (beat == null) return null;

  final peaks = _peaks(samples, rate, beat.rate);
  final gaps = [
    for (var i = 1; i < peaks.length; i++)
      if ((peaks[i] - peaks[i - 1]) / rate * 1000 case final g
          when g >= 300 && g <= 1500)
        g,
  ];
  final counted = peaks.length >= 4 && gaps.length >= 3
      ? (60000 / median(gaps)).round()
      : null;

  // Two ways of counting. When they disagree, believe the likelier one.
  var heart = beat.rate;
  var agree = false;
  if (counted != null && counted >= 45 && counted <= 200) {
    int off(int r) => math.min((r - 60).abs(), (r - 100).abs());
    if ((heart - counted).abs() / counted <= .15) {
      agree = true;
    } else if (heart < 55 && counted >= 55) {
      heart = counted;
    } else if (!(counted < 55 && heart >= 55) && off(counted) < off(heart)) {
      heart = counted;
    }
  }

  final hrv = peaks.length < 4 ? null : _hrv(gaps);
  final score =
      math.min(40, (beat.snr - 1) * 10) +
      beat.quality * 30 +
      math.min(20, samples.length / (rate * scanSeconds) * 20) +
      (agree ? 10 : (hrv != null ? 5 : 0));
  return Reading(
    heartRate: heart,
    hrv: hrv,
    quality: beat.quality,
    accuracy: score.round().clamp(30, 99),
  );
}
