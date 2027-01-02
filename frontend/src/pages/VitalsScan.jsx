import React, { useState, useRef, useEffect, useCallback } from 'react';
import { useNavigate } from 'react-router-dom';
import { athleteHome } from '../homeRoutes';
import axios from 'axios';
import AthleteShell from '../components/common/AthleteShell';
import API_BASE_URL from '../config';
import Title from '../components/motion/Title';
import Stats from '../components/common/Stats';

const getAcademyId = () => localStorage.getItem('academyId') || '';

// ── Signal Processing Utilities ─────────────────────────────────────────────

/**
 * Cooley-Tukey radix-2 FFT (in-place, iterative).
 * Accepts real-valued signal, returns magnitude spectrum.
 * Input length is zero-padded to next power of 2.
 */
function fft(signal) {
  // Pad to next power of 2
  let n = 1;
  while (n < signal.length) n <<= 1;

  // Build complex arrays (real, imag)
  const re = new Float64Array(n);
  const im = new Float64Array(n);
  for (let i = 0; i < signal.length; i++) re[i] = signal[i];

  // Bit-reversal permutation
  let j = 0;
  for (let i = 0; i < n; i++) {
    if (i < j) {
      [re[i], re[j]] = [re[j], re[i]];
      [im[i], im[j]] = [im[j], im[i]];
    }
    let m = n >> 1;
    while (m >= 1 && j >= m) { j -= m; m >>= 1; }
    j += m;
  }

  // FFT butterfly
  for (let size = 2; size <= n; size <<= 1) {
    const halfSize = size >> 1;
    const angle = -2 * Math.PI / size;
    const wRe = Math.cos(angle);
    const wIm = Math.sin(angle);

    for (let i = 0; i < n; i += size) {
      let curRe = 1, curIm = 0;
      for (let k = 0; k < halfSize; k++) {
        const tRe = curRe * re[i + k + halfSize] - curIm * im[i + k + halfSize];
        const tIm = curRe * im[i + k + halfSize] + curIm * re[i + k + halfSize];
        re[i + k + halfSize] = re[i + k] - tRe;
        im[i + k + halfSize] = im[i + k] - tIm;
        re[i + k] += tRe;
        im[i + k] += tIm;
        const newCurRe = curRe * wRe - curIm * wIm;
        curIm = curRe * wIm + curIm * wRe;
        curRe = newCurRe;
      }
    }
  }

  // Magnitude spectrum (only first half — symmetric)
  const mag = new Float64Array(n >> 1);
  for (let i = 0; i < mag.length; i++) {
    mag[i] = Math.sqrt(re[i] * re[i] + im[i] * im[i]);
  }

  return { mag, n };
}

/**
 * Hann window — reduces spectral leakage for cleaner FFT peaks.
 */
function hannWindow(signal) {
  const n = signal.length;
  const windowed = new Array(n);
  for (let i = 0; i < n; i++) {
    windowed[i] = signal[i] * (0.5 - 0.5 * Math.cos(2 * Math.PI * i / (n - 1)));
  }
  return windowed;
}

/**
 * Remove linear trend (detrend) from signal.
 */
function detrend(signal) {
  const n = signal.length;
  if (n < 2) return signal;
  const first = signal[0];
  const last = signal[n - 1];
  const slope = (last - first) / (n - 1);
  return signal.map((v, i) => v - (first + slope * i));
}

/**
 * Parabolic interpolation around FFT peak for sub-bin frequency accuracy.
 * Refines the peak position between discrete FFT bins.
 */
function parabolicInterp(mag, peakIdx) {
  if (peakIdx <= 0 || peakIdx >= mag.length - 1) return peakIdx;
  const alpha = mag[peakIdx - 1];
  const beta = mag[peakIdx];
  const gamma = mag[peakIdx + 1];
  const denom = alpha - 2 * beta + gamma;
  if (Math.abs(denom) < 1e-10) return peakIdx;
  const p = 0.5 * (alpha - gamma) / denom;
  return peakIdx + p;
}

/**
 * Single-window FFT heart rate with harmonic correction.
 * Returns { heartRate, quality, snr } or null.
 */
function _fftSingleWindow(signal, sampleRate) {
  const detrended = detrend(signal);
  const windowed = hannWindow(detrended);
  const { mag, n } = fft(windowed);

  const freqRes = sampleRate / n;
  const minBin = Math.ceil(0.75 / freqRes);
  const maxBin = Math.floor(3.33 / freqRes);
  if (minBin >= maxBin || maxBin >= mag.length) return null;

  // Find spectral peaks
  const peaks = [];
  for (let i = minBin + 1; i < maxBin; i++) {
    if (mag[i] > mag[i - 1] && mag[i] > mag[i + 1]) {
      peaks.push({ idx: i, val: mag[i] });
    }
  }
  peaks.sort((a, b) => b.val - a.val);
  if (peaks.length === 0) return null;

  let peakIdx = peaks[0].idx;
  let peakVal = peaks[0].val;

  // Band stats
  let bandSum = 0, bandCount = 0;
  for (let i = minBin; i <= maxBin; i++) { bandSum += mag[i]; bandCount++; }
  if (peakVal < 1e-6) return null;

  // ── Harmonic correction ──
  // Sub-harmonics are very common in PPG — the dicrotic notch creates
  // a half-frequency peak that can be STRONGER than the true HR peak.
  // Strategy: always check if 2x frequency has any presence.
  const peakBPM = peakIdx * freqRes * 60;

  if (peakBPM < 75) {
    const harmonicBin = Math.round(peakIdx * 2);
    if (harmonicBin <= maxBin && harmonicBin < mag.length) {
      let hMax = 0, hIdx = harmonicBin;
      for (let i = Math.max(minBin, harmonicBin - 3); i <= Math.min(maxBin, harmonicBin + 3); i++) {
        if (mag[i] > hMax) { hMax = mag[i]; hIdx = i; }
      }
      // For <55 BPM: use harmonic if it has ANY meaningful energy (>20% of peak)
      // For 55-75 BPM: use harmonic only if it's comparable (>60% of peak)
      const threshold = peakBPM < 55 ? 0.20 : 0.60;
      if (hMax > peakVal * threshold) {
        peakIdx = hIdx;
        peakVal = hMax;
      }
    }
  }

  const refinedIdx = parabolicInterp(mag, peakIdx);
  const heartRate = Math.round(refinedIdx * freqRes * 60);
  if (heartRate < 45 || heartRate > 200) return null;

  const bandAvg = bandSum / bandCount;
  const snr = bandAvg > 0 ? peakVal / bandAvg : 0;
  const quality = Math.max(0, Math.min(1, (snr - 1.2) / 4));

  return { heartRate, quality, snr };
}

/**
 * Ensemble FFT: splits signal into overlapping windows, runs FFT on each,
 * takes the median HR. This eliminates outlier windows caused by motion
 * artifacts and gives much more consistent results scan-to-scan.
 *
 * For a 15s signal at 30fps (450 samples), uses ~6 overlapping 8s windows.
 */
function fftHeartRate(signal, sampleRate) {
  const windowLen = Math.round(sampleRate * 8); // 8-second windows
  const stepSize = Math.round(sampleRate * 2);  // 2-second steps (75% overlap)

  if (signal.length < windowLen) {
    // Signal too short for windowing — single pass
    return _fftSingleWindow(signal, sampleRate);
  }

  const results = [];
  for (let start = 0; start + windowLen <= signal.length; start += stepSize) {
    const window = signal.slice(start, start + windowLen);
    const r = _fftSingleWindow(window, sampleRate);
    if (r) results.push(r);
  }

  if (results.length === 0) return _fftSingleWindow(signal, sampleRate);

  // Take median HR from all windows (robust to outlier windows)
  const hrs = results.map(r => r.heartRate).sort((a, b) => a - b);
  const medianHR = hrs[Math.floor(hrs.length / 2)];

  // Average quality and SNR from windows within ±10 BPM of median
  const close = results.filter(r => Math.abs(r.heartRate - medianHR) <= 10);
  const avgQuality = close.reduce((s, r) => s + r.quality, 0) / close.length;
  const avgSNR = close.reduce((s, r) => s + r.snr, 0) / close.length;

  return { heartRate: medianHR, quality: avgQuality, snr: avgSNR };
}

/**
 * Adaptive peak detection for HRV calculation (time-domain).
 * Only used for RMSSD — FFT handles the HR.
 * Uses FFT-derived HR to set expected peak spacing for guided detection.
 */
function detectPeaks(signal, sampleRate, expectedHR) {
  // Simple moving average subtraction (detrend)
  const windowSize = Math.round(sampleRate * 1.5);
  const detrended = new Array(signal.length);
  for (let i = 0; i < signal.length; i++) {
    const start = Math.max(0, i - windowSize);
    const end = Math.min(signal.length, i + windowSize + 1);
    let sum = 0;
    for (let j = start; j < end; j++) sum += signal[j];
    detrended[i] = signal[i] - sum / (end - start);
  }

  // Use expected HR to set min peak distance (allow 40% faster than expected)
  const expectedInterval = expectedHR ? (60 / expectedHR) * sampleRate : sampleRate * 0.3;
  const minPeakDistance = Math.round(expectedInterval * 0.6);
  const peaks = [];

  // Adaptive threshold — lower to 25% to catch more peaks (outlier rejection handles noise)
  const windowLen = Math.round(sampleRate * 2);
  const threshold = new Array(signal.length).fill(0);
  for (let i = 0; i < signal.length; i++) {
    const start = Math.max(0, i - windowLen);
    const end = Math.min(signal.length, i + windowLen);
    let maxVal = 0;
    for (let j = start; j < end; j++) {
      maxVal = Math.max(maxVal, Math.abs(detrended[j]));
    }
    threshold[i] = maxVal * 0.25;
  }

  let lastPeak = -minPeakDistance;
  for (let i = 2; i < detrended.length - 2; i++) {
    if (
      detrended[i] > detrended[i - 1] &&
      detrended[i] > detrended[i + 1] &&
      detrended[i] > threshold[i] &&
      i - lastPeak >= minPeakDistance
    ) {
      peaks.push(i);
      lastPeak = i;
    }
  }

  return peaks;
}

/**
 * Calculate HRV (RMSSD) from detected peaks.
 * Uses median-based IBI outlier rejection to prevent noise from inflating HRV.
 * Caps RMSSD at 150ms (physiological maximum for healthy athletes).
 */
function calculateHRV(peaks, sampleRate) {
  if (peaks.length < 4) return null;

  // Collect raw IBIs
  const rawIbis = [];
  for (let i = 1; i < peaks.length; i++) {
    const ibi = ((peaks[i] - peaks[i - 1]) / sampleRate) * 1000;
    if (ibi >= 300 && ibi <= 1500) rawIbis.push(ibi);
  }

  if (rawIbis.length < 3) return null;

  // Median-based outlier rejection: remove IBIs deviating >35% from median
  const sorted = [...rawIbis].sort((a, b) => a - b);
  const median = sorted[Math.floor(sorted.length / 2)];
  const ibis = rawIbis.filter(ibi => Math.abs(ibi - median) / median <= 0.35);

  if (ibis.length < 3) return null;

  // RMSSD: Root Mean Square of Successive Differences
  let sumSquaredDiff = 0;
  let diffCount = 0;
  for (let i = 1; i < ibis.length; i++) {
    const diff = ibis[i] - ibis[i - 1];
    sumSquaredDiff += diff * diff;
    diffCount++;
  }

  if (diffCount === 0) return null;

  let rmssd = Math.sqrt(sumSquaredDiff / diffCount);

  // Cap at 150ms — physiological ceiling for even elite athletes
  rmssd = Math.min(150, rmssd);

  return Math.round(rmssd * 10) / 10;
}

/**
 * Main signal processing pipeline.
 * FFT for HR (robust), peak detection for HRV (needs IBI).
 * Auto-retries with middle 60% of signal on failure.
 */
function processSignal(samples, sampleRate) {
  // First pass: full signal
  let result = _processPass(samples, sampleRate);
  if (result) return result;

  // Auto-retry: trim noisy start/end, use middle 60%
  const trimStart = Math.floor(samples.length * 0.2);
  const trimEnd = Math.floor(samples.length * 0.8);
  const trimmed = samples.slice(trimStart, trimEnd);
  if (trimmed.length < sampleRate * 3) return null;

  return _processPass(trimmed, sampleRate);
}

function _processPass(samples, sampleRate) {
  // FFT-based heart rate
  const fftResult = fftHeartRate(samples, sampleRate);
  if (!fftResult) return null;

  // Peak-based HR + HRV — pass FFT HR to guide peak spacing
  const peaks = detectPeaks(samples, sampleRate, fftResult.heartRate);
  let peakHR = null;

  if (peaks.length >= 4) {
    const ibis = [];
    for (let i = 1; i < peaks.length; i++) {
      const ibi = ((peaks[i] - peaks[i - 1]) / sampleRate) * 1000;
      if (ibi >= 300 && ibi <= 1500) ibis.push(ibi);
    }
    if (ibis.length >= 3) {
      const sorted = [...ibis].sort((a, b) => a - b);
      const medianIBI = sorted[Math.floor(sorted.length / 2)];
      peakHR = Math.round(60000 / medianIBI);
    }
  }

  // Cross-validate: if both FFT and peak HR exist, use the one in the
  // more physiologically likely range. If they agree (within 15%), trust FFT.
  let finalHR = fftResult.heartRate;
  let crossValidated = false;

  if (peakHR && peakHR >= 45 && peakHR <= 200) {
    const diff = Math.abs(fftResult.heartRate - peakHR) / peakHR;
    if (diff <= 0.15) {
      // Both methods agree — high confidence, use FFT (more precise)
      crossValidated = true;
    } else if (fftResult.heartRate < 55 && peakHR >= 55) {
      // FFT likely caught sub-harmonic, peak-based is more trustworthy
      finalHR = peakHR;
    } else if (peakHR < 55 && fftResult.heartRate >= 55) {
      // Peak detection missed beats, FFT is better
      finalHR = fftResult.heartRate;
    } else {
      // Disagreement — use whichever is closer to 60-100 BPM (resting range)
      const fftDist = Math.min(Math.abs(fftResult.heartRate - 60), Math.abs(fftResult.heartRate - 100));
      const peakDist = Math.min(Math.abs(peakHR - 60), Math.abs(peakHR - 100));
      finalHR = fftDist <= peakDist ? fftResult.heartRate : peakHR;
    }
  }

  if (finalHR < 45 || finalHR > 200) return null;

  // HRV from peaks
  const hrv = calculateHRV(peaks, sampleRate);

  // Accuracy estimate
  const snrScore = Math.min(40, (fftResult.snr - 1) * 10);
  const qualityScore = fftResult.quality * 30;
  const expectedSamples = sampleRate * SCAN_DURATION;
  const dataScore = Math.min(20, (samples.length / expectedSamples) * 20);
  // Cross-validation bonus: both methods agreeing = much higher confidence
  const validationBonus = crossValidated ? 10 : (hrv != null ? 5 : 0);
  const accuracy = Math.min(99, Math.max(30, Math.round(snrScore + qualityScore + dataScore + validationBonus)));

  return {
    heartRate: finalHR,
    hrv: hrv != null ? hrv : null,
    quality: fftResult.quality,
    snr: fftResult.snr,
    accuracy,
  };
}


// ── Main Component ──────────────────────────────────────────────────────────

const SCAN_DURATION = 15; // seconds
const TARGET_FPS = 30;

export default function VitalsScan() {
  const navigate = useNavigate();
  const athleteName = (localStorage.getItem('athleteName') || '').trim();
  const academyId = getAcademyId();

  // States
  const [phase, setPhase] = useState('intro'); // intro | scanning | processing | results | error
  const [countdown, setCountdown] = useState(SCAN_DURATION);
  const [fingerDetected, setFingerDetected] = useState(false);
  const [liveHR, setLiveHR] = useState(null);
  const [signalStrength, setSignalStrength] = useState(0);
  const [results, setResults] = useState(null);
  const [saved, setSaved] = useState('saving'); // saving, saved or failed
  const [alreadyDone, setAlreadyDone] = useState(false);
  const [error, setError] = useState('');

  // Refs
  const videoRef = useRef(null);
  const canvasRef = useRef(null);
  const streamRef = useRef(null);
  const samplesRef = useRef([]);
  const frameTimesRef = useRef([]);
  const animFrameRef = useRef(null);
  const scanStartRef = useRef(null);
  const liveBufferRef = useRef([]);
  const fingerGraceRef = useRef(0);
  const liveHRHistoryRef = useRef([]); // rolling median for stable live HR

  // Check if already submitted today
  useEffect(() => {
    if (!athleteName) { navigate('/login'); return; }
    const checkToday = async () => {
      try {
        const res = await axios.get(
          `${API_BASE_URL}/vitals/today/${encodeURIComponent(athleteName)}`,
          { params: { academy_id: academyId } }
        );
        if (res.data.submitted) {
          setAlreadyDone(true);
          setResults({
            heartRate: res.data.data.heart_rate,
            hrv: res.data.data.hrv,
            quality: res.data.data.signal_quality,
          });
          setPhase('results');
        }
      } catch { /* ignore */ }
    };
    checkToday();
  }, [athleteName, academyId, navigate]);

  // Cleanup camera on unmount
  useEffect(() => {
    return () => {
      if (streamRef.current) {
        streamRef.current.getTracks().forEach(t => t.stop());
      }
      if (animFrameRef.current) {
        cancelAnimationFrame(animFrameRef.current);
      }
    };
  }, []);

  const startCamera = useCallback(async () => {
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: {
          facingMode: 'environment',
          width: { ideal: 320 },
          height: { ideal: 240 },
          frameRate: { ideal: TARGET_FPS },
        },
      });

      streamRef.current = stream;
      const video = videoRef.current;
      video.srcObject = stream;
      await video.play();

      // Enable torch (flash) for consistent illumination
      const track = stream.getVideoTracks()[0];
      const capabilities = track.getCapabilities?.();
      if (capabilities?.torch) {
        await track.applyConstraints({ advanced: [{ torch: true }] });
      }

      return true;
    } catch (err) {
      console.error('Camera access failed:', err);
      setError('Camera access denied. Please allow camera permission and try again.');
      setPhase('error');
      return false;
    }
  }, []);

  const stopCamera = useCallback(() => {
    if (streamRef.current) {
      streamRef.current.getTracks().forEach(t => t.stop());
      streamRef.current = null;
    }
    if (animFrameRef.current) {
      cancelAnimationFrame(animFrameRef.current);
      animFrameRef.current = null;
    }
  }, []);

  const processFrame = useCallback(() => {
    const video = videoRef.current;
    const canvas = canvasRef.current;
    if (!video || !canvas || video.readyState < 2) {
      animFrameRef.current = requestAnimationFrame(processFrame);
      return;
    }

    const ctx = canvas.getContext('2d', { willReadFrequently: true });
    canvas.width = 64;
    canvas.height = 48;
    ctx.drawImage(video, 0, 0, 64, 48);

    const imageData = ctx.getImageData(0, 0, 64, 48);
    const pixels = imageData.data;

    let redSum = 0;
    let greenSum = 0;
    const pixelCount = pixels.length / 4;
    for (let i = 0; i < pixels.length; i += 4) {
      redSum += pixels[i];
      greenSum += pixels[i + 1];
    }
    const avgRed = redSum / pixelCount;
    const avgGreen = greenSum / pixelCount;

    // Finger detection — just a UI hint, NOT a gate for data collection
    const isFingerOn = avgRed > 35 && avgRed > avgGreen;

    if (isFingerOn) {
      fingerGraceRef.current = 25;
      setFingerDetected(true);
    } else {
      fingerGraceRef.current = Math.max(0, fingerGraceRef.current - 1);
      if (fingerGraceRef.current <= 0) {
        setFingerDetected(false);
      }
    }

    const now = performance.now();

    if (scanStartRef.current) {
      // ALWAYS collect frames — FFT filters out noise from bad frames
      samplesRef.current.push(avgRed);
      frameTimesRef.current.push(now);

      // Live signal strength
      const recent = samplesRef.current.slice(-30);
      if (recent.length >= 10) {
        const mean = recent.reduce((a, b) => a + b, 0) / recent.length;
        const variance = recent.reduce((s, v) => s + (v - mean) ** 2, 0) / recent.length;
        setSignalStrength(Math.min(1, variance / 6));
      }

      // Live HR preview — rolling median of recent FFT estimates for stability
      liveBufferRef.current.push(avgRed);
      if (liveBufferRef.current.length > TARGET_FPS * 8 && liveBufferRef.current.length % (TARGET_FPS * 2) < 2) {
        const buf = liveBufferRef.current.slice(-TARGET_FPS * 8);
        const fftResult = _fftSingleWindow(buf, TARGET_FPS);
        if (fftResult && fftResult.heartRate >= 45 && fftResult.heartRate <= 200) {
          const history = liveHRHistoryRef.current;
          history.push(fftResult.heartRate);
          if (history.length > 5) history.shift();
          // Show median of last 5 estimates — much more stable
          const sorted = [...history].sort((a, b) => a - b);
          setLiveHR(sorted[Math.floor(sorted.length / 2)]);
        }
      }

      // Countdown
      const elapsed = (now - scanStartRef.current) / 1000;
      setCountdown(Math.max(0, Math.ceil(SCAN_DURATION - elapsed)));

      if (elapsed >= SCAN_DURATION) {
        finishScan();
        return;
      }
    }

    animFrameRef.current = requestAnimationFrame(processFrame);
  }, []);

  const startScan = useCallback(async () => {
    samplesRef.current = [];
    frameTimesRef.current = [];
    liveBufferRef.current = [];
    fingerGraceRef.current = 0;
    liveHRHistoryRef.current = [];
    setCountdown(SCAN_DURATION);
    setLiveHR(null);
    setSignalStrength(0);
    setFingerDetected(false);
    setPhase('scanning');

    const ok = await startCamera();
    if (!ok) return;

    scanStartRef.current = performance.now();
    animFrameRef.current = requestAnimationFrame(processFrame);
  }, [startCamera, processFrame]);

  const finishScan = useCallback(() => {
    stopCamera();
    setPhase('processing');

    const samples = samplesRef.current;
    const times = frameTimesRef.current;

    if (samples.length < TARGET_FPS * 3) {
      setError('Not enough data captured. Keep your finger on the camera for the full scan. Press gently and stay still.');
      setPhase('error');
      return;
    }

    // Calculate actual sample rate from frame timestamps
    const actualDuration = (times[times.length - 1] - times[0]) / 1000;
    const actualFPS = samples.length / actualDuration;

    // Process with FFT + auto-retry
    const metrics = processSignal(samples, actualFPS);

    if (!metrics) {
      setError('Could not detect a reliable heart rate. Make sure your finger fully covers the camera and flash, stay still, and try again.');
      setPhase('error');
      return;
    }

    if (metrics.quality < 0.08) {
      setError(`Signal quality too low. Press your finger gently on the camera + flash, keep still for the full ${SCAN_DURATION} seconds.`);
      setPhase('error');
      return;
    }

    setResults(metrics);
    setPhase('results');
    saveVitals(metrics);
  }, [stopCamera]);

  const saveVitals = async (metrics) => {
    setSaved('saving');
    try {
      await axios.post(
        `${API_BASE_URL}/vitals?academy_id=${academyId}`,
        {
          athlete_name: athleteName,
          heart_rate: metrics.heartRate,
          hrv: metrics.hrv != null ? metrics.hrv : 0,
          signal_quality: metrics.quality,
        }
      );
      setSaved('saved');
    } catch (err) {
      console.error('Failed to save vitals:', err);
      setSaved('failed');
    }
  };

  const handleRetry = () => {
    setError('');
    setResults(null);
    setPhase('intro');
  };

  // ── RENDER ──────────────────────────────────────────────────────────────────

  // HR zones based on AHA (American Heart Association) clinical guidelines
  // Normal resting HR: 60-100 BPM for adults
  // Athletes: 40-60 BPM is common due to cardiovascular conditioning
  // Tachycardia: >100 BPM at rest
  const getHRZone = (hr) => {
    if (!hr) return {};
    if (hr < 50) return { label: 'Athletic' };
    if (hr < 60) return { label: 'Low normal' };
    if (hr <= 100) return { label: 'Normal' };
    if (hr <= 120) return { label: 'Elevated', tone: 'text-easy' };
    return { label: 'High', tone: 'text-rest' };
  };

  const getHRVStatus = (hrv) => {
    if (hrv == null) return {};
    if (hrv >= 50) return { label: 'Excellent recovery', tone: 'text-go' };
    if (hrv >= 30) return { label: 'Good recovery', tone: 'text-go' };
    if (hrv >= 20) return { label: 'Moderate', tone: 'text-easy' };
    return { label: 'Low, fatigued', tone: 'text-rest' };
  };

  const getQualityLabel = (q) => (q >= 0.8 ? 'Excellent' : q >= 0.6 ? 'Good' : q >= 0.4 ? 'Fair' : 'Low');
  const getAccuracyLabel = (a) => (a >= 80 ? 'High' : a >= 60 ? 'Moderate' : a >= 45 ? 'Fair' : 'Low');
  const link = 'min-h-[44px] text-soft hover:text-ink underline underline-offset-4 t-label font-semibold';

  return (
    <AthleteShell current="vitals" bare>
    <div className="px-5 py-6 md:px-12 lg:min-h-screen lg:flex lg:items-center">
      <div className="page-enter w-full max-w-3xl mx-auto">

        {/* Hidden video + canvas for camera processing */}
        <video ref={videoRef} playsInline muted className="hidden" />
        <canvas ref={canvasRef} className="hidden" />

        {/* ── INTRO ── */}
        {phase === 'intro' && (
          <>
            <Title>Vitals Scan</Title>
            <p className="text-soft mt-2">Measure your heart rate & recovery in just {SCAN_DURATION} seconds</p>

            <h2 className="font-semibold mt-12 mb-2">How it works</h2>
            <ol>
              {[
                'Place your fingertip gently over the rear camera and flash',
                `Hold still for ${SCAN_DURATION} seconds. The camera reads your pulse through your skin`,
                'Get your heart rate and HRV (recovery score) instantly',
              ].map((text, i) => (
                <li key={text} className="flex items-baseline gap-6 py-4 border-b border-line">
                  <span className="t-sub tabular-nums w-4 shrink-0">{i + 1}</span>
                  <span>{text}</span>
                </li>
              ))}
            </ol>

            <button type="button" onClick={startScan} className="btn t-body min-h-[56px] w-full sm:w-auto sm:px-12 mt-6">Start scan</button>
            <div className="flex gap-6 mt-6">
              <button type="button" onClick={() => navigate('/checkin')} className={link}>Check-in</button>
              <button type="button" onClick={() => navigate(athleteHome())} className={link}>Dashboard</button>
            </div>
          </>
        )}

        {/* ── SCANNING ── */}
        {phase === 'scanning' && (
          <div className="text-center">
            {/* Two rings leave the circle with each beat while a finger is on it. */}
            <div className="relative w-56 h-56 mx-auto">
              {fingerDetected && [0, 0.5].map((d) => (
                <span key={d} className="beat absolute inset-4 rounded-full border-2 border-accent" style={{ animationDelay: `${d}s` }} />
              ))}
              <div className={`absolute inset-4 rounded-full border-2 bg-paper flex flex-col items-center justify-center ${fingerDetected ? 'border-accent' : 'border-edge'}`}>
                {fingerDetected && liveHR ? (
                  <><span className="t-title tabular-nums">{liveHR}</span><span className="t-label text-soft">BPM</span></>
                ) : (
                  <span className="t-label text-soft px-4">{fingerDetected ? 'Detecting...' : 'Place finger'}</span>
                )}
              </div>
            </div>

            <p className="font-semibold mt-6" role="status">{fingerDetected ? 'Finger detected, scanning' : 'Place finger on camera'}</p>
            <p className="text-soft t-label mt-1">Keep your finger still and press gently</p>

            <p className="t-title tabular-nums mt-12">{countdown} <span className="normal-case">s</span></p>
            <div className="h-2 rounded-full bg-line overflow-hidden mt-4">
              <div className="h-full bg-accent rounded-full transition-all duration-1000 ease-linear" style={{ width: `${((SCAN_DURATION - countdown) / SCAN_DURATION) * 100}%` }} />
            </div>

            <div className={`flex items-end justify-center gap-4 mt-6 t-label text-soft ${fingerDetected ? '' : 'invisible'}`}>
              Signal
              <span className="flex items-end gap-1 pb-1" aria-hidden="true">
                {[0.2, 0.4, 0.6, 0.8, 1.0].map((threshold, i) => (
                  <span key={i} className={`w-2 rounded-sm transition-colors ${signalStrength >= threshold ? 'bg-ink' : 'bg-line'}`} style={{ height: `${8 + i * 3}px` }} />
                ))}
              </span>
            </div>
          </div>
        )}

        {/* ── PROCESSING ── */}
        {phase === 'processing' && (
          <div role="status">
            <h1 className="t-title waiting">Analyzing signal</h1>
            <p className="text-soft mt-2">Processing {samplesRef.current.length} data points...</p>
          </div>
        )}

        {/* ── RESULTS ── */}
        {phase === 'results' && results && (
          <>
            <Title>{alreadyDone ? "Today's vitals" : 'Scan complete'}</Title>
            <p className={`mt-2 ${!alreadyDone && saved === 'failed' ? 'text-rest' : 'text-soft'}`} role="status">
              {alreadyDone ? 'Already submitted today' : { saving: 'Saving to your profile...', saved: 'Your vitals have been recorded', failed: "Your vitals didn't save. They are still here, so check your connection and try again." }[saved]}
            </p>
            {!alreadyDone && saved === 'failed' && <button type="button" onClick={() => saveVitals(results)} className="btn-line mt-4">Save again</button>}

            <Stats className="mt-6" items={[
              { label: 'Heart rate (BPM)', value: results.heartRate, sub: getHRZone(results.heartRate).label, tone: getHRZone(results.heartRate).tone },
              { label: 'HRV, recovery index (ms)', value: results.hrv || '–', sub: getHRVStatus(results.hrv || null).label, tone: getHRVStatus(results.hrv || null).tone },
            ]} />
            <p className="text-soft t-label mt-4 max-w-[36rem]">
              {results.hrv
                ? 'Higher HRV = better recovery. Tracks how ready your body is for training.'
                : 'HRV could not be measured this scan. Try holding steadier next time.'}
            </p>

            <dl className="mt-6">
              {[
                results.accuracy != null && ['Estimated accuracy', getAccuracyLabel(results.accuracy), results.accuracy],
                results.quality != null && ['Signal quality', getQualityLabel(results.quality), Math.round(results.quality * 100)],
              ].filter(Boolean).map(([label, word, percent]) => (
                <div key={label} className="grid grid-cols-[minmax(0,1fr)_auto] sm:grid-cols-[180px_minmax(0,1fr)_140px] items-center gap-x-6 gap-y-2 py-4 border-b border-line">
                  <dt className="font-semibold">{label}</dt>
                  <dd className="order-last sm:order-none col-span-2 sm:col-span-1 h-2 rounded-full bg-line overflow-hidden" aria-hidden="true"><span className="bar-grow block h-full rounded-full bg-soft" style={{ width: `${percent}%` }} /></dd>
                  <dd className="text-right tabular-nums">{word}, {percent}%</dd>
                </div>
              ))}
            </dl>
            {results.accuracy != null && (
              <p className="text-soft t-label mt-4 max-w-[36rem]">
                Based on signal strength, data quality, and scan completeness.
                {results.accuracy < 60 ? ' Try again in a darker environment with steady finger pressure.' : ''}
              </p>
            )}

            <div className="flex flex-wrap items-center gap-6 mt-6">
              <button type="button" onClick={() => navigate('/checkin')} className="btn min-h-[56px] t-body">Continue to check-in</button>
              <button type="button" onClick={() => navigate(athleteHome())} className={link}>Dashboard</button>
            </div>
          </>
        )}

        {/* ── ERROR ── */}
        {phase === 'error' && (
          <>
            <h1 className="t-title">Scan failed</h1>
            <p className="mt-2 max-w-[36rem]" role="alert">{error}</p>

            <h2 className="font-semibold mt-12 mb-2">Tips for a good scan</h2>
            <ul>
              {[
                'Cover both the camera lens AND flash completely',
                'Press gently. Too hard blocks blood flow',
                'Stay completely still during the scan',
                'Avoid scanning in bright sunlight',
              ].map((tip) => <li key={tip} className="py-4 border-b border-line text-soft">{tip}</li>)}
            </ul>

            <div className="flex flex-wrap items-center gap-6 mt-6">
              <button type="button" onClick={handleRetry} className="btn min-h-[56px] t-body">Try again</button>
              <button type="button" onClick={() => navigate('/checkin')} className={link}>Skip and go to check-in</button>
            </div>
          </>
        )}
      </div>
    </div>
    </AthleteShell>
  );
}
