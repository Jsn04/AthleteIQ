#!/usr/bin/env python3
"""Renders MindLab's background music: one original track per exercise, in the
style of Chinese meditation music (pentatonic scales, guzheng, xiao, dizi,
guqin, yangqin, singing bowls, water and wind). Every sound is synthesised
here, so the music is ours and royalty-free.

    python3 tool/mindlab_music.py            # all five tracks
    python3 tool/mindlab_music.py box sigh   # just these

Needs numpy, scipy and ffmpeg. Writes assets/mindlab/music/<exercise id>.mp3.

Each track is built as one cycle of a circle: notes that ring past the end
wrap round to the start, and the reverb is a circular convolution, so the
file loops with no seam.
"""

import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import butter, sosfilt, sosfiltfilt

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'mindlab', 'music')
TAU = 2 * np.pi


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def penta(gong_pc, lo, hi):
    """Notes of the gong-mode pentatonic on [gong_pc] between midi lo and hi."""
    return [m for m in range(lo, hi + 1) if (m - gong_pc) % 12 in (0, 2, 4, 7, 9)]


def snap(pool, m, pcs=None):
    cands = [p for p in pool if pcs is None or p % 12 in pcs]
    return min(cands, key=lambda p: abs(p - m))


def smooth(x, a, b):
    """0 before a, 1 after b, a smooth S between."""
    return np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))


def lp(x, fc, order=2):
    return sosfilt(butter(order, fc, fs=SR, output='sos'), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], btype='band', fs=SR, output='sos'), x)


def hp(x, fc, order=2):
    return sosfilt(butter(order, fc, btype='high', fs=SR, output='sos'), x)


# ---------------------------------------------------------------- the mixer --

class Track:
    def __init__(self, seconds, seed):
        self.L = int(round(seconds * SR))
        self.seconds = self.L / SR
        self.dry = np.zeros((2, self.L))
        self.send = np.zeros((2, self.L))
        self.rng = np.random.default_rng(seed)

    def _wrap_add(self, buf, x2, i):
        i %= self.L
        pos, m = 0, x2.shape[1]
        while pos < m:
            take = min(m - pos, self.L - i)
            buf[:, i:i + take] += x2[:, pos:pos + take]
            pos += take
            i = 0

    def add(self, x, at, pan=0.0, gain=1.0, send=0.3):
        """Adds mono [x] at [at] seconds, panned -1 (left) to 1 (right)."""
        ang = (pan + 1) * np.pi / 4
        x2 = np.vstack([x * np.cos(ang), x * np.sin(ang)]) * gain
        i = int(round(at * SR))
        self._wrap_add(self.dry, x2, i)
        if send:
            self._wrap_add(self.send, x2 * send, i)

    def bed(self, left, right, gain=1.0, send=0.2):
        """Adds a whole-length stereo bed (already exactly one loop long)."""
        x2 = np.vstack([left, right]) * gain
        self.dry += x2
        self.send += x2 * send

    def t(self):
        return np.arange(self.L) / SR

    def cyc(self, f):
        """[f] nudged so it fits a whole number of cycles in the loop."""
        return max(1, round(f * self.seconds)) / self.seconds

    def noise(self, lo, hi, tilt=0.0):
        """Loop-length band of noise, seamless by construction."""
        X = np.fft.rfft(self.rng.standard_normal(self.L))
        f = np.fft.rfftfreq(self.L, 1 / SR)
        f[0] = 1e-3
        mag = 1 / np.sqrt(1 + (lo / f) ** 4) / np.sqrt(1 + (f / hi) ** 4) * (f / 1000) ** tilt
        y = np.fft.irfft(X * mag, self.L)
        return y / (y.std() + 1e-12)

    def lfo(self, rate, depth=1.0):
        """A slow, seamless wobble around 0 (sum of two loop-fitted sines)."""
        t = self.t()
        a = np.sin(TAU * self.cyc(rate) * t + self.rng.uniform(0, TAU))
        b = np.sin(TAU * self.cyc(rate * 1.618) * t + self.rng.uniform(0, TAU))
        return depth * (0.65 * a + 0.35 * b)

    def render(self, name, rt60, damp=0.55, target_db=-11.0):
        ir = reverb_ir(rt60, damp, self.rng)
        out = self.dry.copy()
        for c in range(2):
            out[c] += np.fft.irfft(
                np.fft.rfft(self.send[c]) * np.fft.rfft(ir[c], self.L), self.L)
        out = master(out, target_db)
        write_mp3(out, name)
        return out


def master(x, target_db):
    """Makes a track sound full on a phone speaker: trims the deep bass a
    small speaker can't play, lifts the clear mid-range, evens out quiet and
    loud passages, then sets the level by what a phone can actually play
    (energy above 180 Hz). All of it circular, so the loop stays seamless."""
    L = x.shape[1]
    f = np.fft.rfftfreq(L, 1 / SR)
    f[0] = 1e-3
    db = (-10 / (1 + (f / 150) ** 2)  # bass shelf down
          + 4 * np.exp(-0.5 * (np.log2(f / 2500) / 0.9) ** 2))  # presence up
    H = 10 ** (db / 20) / np.sqrt(1 + (40 / f) ** 4) / np.sqrt(1 + (f / 15000) ** 4)
    x = np.fft.irfft(np.fft.rfft(x, axis=1) * H, L, axis=1)
    # Gentle leveller (about 2:1): quiet stretches come up, swells go down.
    env = np.sqrt(uniform_filter1d((x ** 2).mean(axis=0), int(0.5 * SR), mode='wrap'))
    ref = np.median(env)
    gain = np.clip((ref / np.maximum(env, ref * 0.05)) ** 0.5, 0.5, 3.0)
    x = x * uniform_filter1d(gain, int(0.3 * SR), mode='wrap')
    audible = np.fft.irfft(np.fft.rfft(x, axis=1) / np.sqrt(1 + (180 / f) ** 4), L, axis=1)
    x *= 10 ** (target_db / 20) / np.sqrt(np.mean(audible ** 2))
    return limit(x)


def limit(x, ceiling=0.89):
    """A look-ahead peak limiter: turns the loudest moments down smoothly
    (no clipping) and keeps the loop seamless."""
    peak = np.abs(x).max(axis=0)
    need = np.minimum(1.0, ceiling / np.maximum(peak, 1e-9))
    hold = minimum_filter1d(need, int(0.06 * SR), mode='wrap')
    gain = uniform_filter1d(hold, int(0.04 * SR), mode='wrap')
    gain = np.minimum(gain, need)  # never let a peak through
    return x * gain


def reverb_ir(rt60, damp, rng):
    n = int(rt60 * 1.1 * SR)
    t = np.arange(n) / SR
    env = 10 ** (-3 * t / rt60)
    pre = int(0.022 * SR)
    ir = np.zeros((2, n + pre))
    w = smooth(t, 0.0, rt60 * 0.45) * damp
    for c in range(2):
        nz = rng.standard_normal(n) * env
        dark = lp(nz, 1800)
        x = (1 - w) * nz + w * dark * 1.6
        x *= 1 - np.exp(-t / 0.012)  # soft onset, no hard first tap
        for _ in range(6):  # a few early reflections
            k = rng.integers(int(0.004 * SR), int(0.06 * SR))
            x[k] += rng.uniform(0.4, 1.0) * rng.choice([-1, 1]) * 3
        ir[c, pre:] = x / np.sqrt(np.sum(x ** 2))
    return ir


def write_mp3(stereo, name):
    os.makedirs(OUT, exist_ok=True)
    pcm = (np.clip(stereo, -1, 1) * 32767).astype('<i2').T.copy()
    with tempfile.TemporaryDirectory() as d:
        wav = os.path.join(d, name + '.wav')
        with wave.open(wav, 'wb') as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        mp3 = os.path.abspath(os.path.join(OUT, name + '.mp3'))
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav,
                        '-c:a', 'libmp3lame', '-b:a', '96k', mp3], check=True)
    print(f'  {name}.mp3  {os.path.getsize(mp3) / 1e6:.2f} MB  {stereo.shape[1] / SR:.0f} s')


# ------------------------------------------------------------ instruments --

def pluck(freq, dur, rng, *, decay=2.5, bright=0.6, harmonics=16, inharm=5e-5,
          pos=0.13, hdecay=0.3, curve=None, click=0.03, detune=0.0):
    """A plucked or struck string, additively: each harmonic dies away on its
    own, the high ones first. [curve] (t -> ratio) bends the pitch."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = np.full(n, freq) if curve is None else freq * curve(t)
    y = np.zeros(n)
    for cents in ([0.0] if not detune else [-detune, detune]):
        phase = TAU * np.cumsum(f * 2 ** (cents / 1200)) / SR
        total = 0.0
        for k in range(1, harmonics + 1):
            r = k * np.sqrt(1 + inharm * k * k)
            if freq * r > 15000:
                break
            a = max(abs(np.sin(np.pi * k * pos)), 0.15) / k ** (2 - bright)
            d = decay / (1 + hdecay * (k - 1))
            y += a * np.exp(-t / d) * np.sin(r * phase + rng.uniform(0, TAU))
            total += a
        y /= total
    y *= 1 - np.exp(-t / 0.0015)
    if click:
        m = int(0.03 * SR)
        nz = hp(rng.standard_normal(m), 1800) * np.exp(-np.arange(m) / (0.005 * SR))
        y[:m] += click * nz
    y[-int(0.03 * SR):] *= np.linspace(1, 0, int(0.03 * SR))
    return y


def guzheng(freq, rng, ornament=None, gain=1.0):
    decay = 2.8 * (260 / freq) ** 0.25
    curve = None
    if ornament == 'press':  # the left hand presses: a singing vibrato
        curve = lambda t: 1 + 0.011 * np.sin(TAU * 5.2 * t) * smooth(t, 0.3, 0.8)
    elif ornament == 'rise':  # plucked a step low, pressed up to pitch
        curve = lambda t: 2 ** (-2 / 12 * (1 - smooth(t, 0.12, 0.32)))
    elif ornament == 'fall':  # released down at the end
        curve = lambda t: 2 ** (-2 / 12 * smooth(t, 0.9, 1.35))
    return gain * pluck(freq, min(4 * decay, 6), rng, decay=decay, bright=0.75,
                        harmonics=18, pos=0.11, curve=curve, click=0.04)


def guqin(freq, rng, slide_to=None, slide_at=0.9, vib=False):
    """Low, woody seven-string zither; the left hand slides while it rings."""
    dur = 6.0
    def curve(t):
        c = np.ones_like(t)
        if slide_to is not None:
            c = c * (slide_to / freq) ** smooth(t, slide_at, slide_at + 0.55)
        if vib:
            c = c * (1 + 0.006 * np.sin(TAU * 3.4 * t) * smooth(t, 0.4, 1.0) * np.exp(-t / 3))
        return c
    y = pluck(freq, dur, rng, decay=3.4, bright=0.25, harmonics=12, pos=0.18,
              hdecay=0.55, curve=curve, click=0.015, inharm=2e-5)
    return lp(y, 2600)


def fanyin(freq, rng):
    """Guqin harmonic: a clear, glassy tone."""
    n = int(3.5 * SR)
    t = np.arange(n) / SR
    y = np.sin(TAU * freq * t) + 0.12 * np.sin(TAU * 2 * freq * t + 1.0) * np.exp(-t / 0.4)
    return y * np.exp(-t / 1.1) * (1 - np.exp(-t / 0.003))


def yangqin(freq, rng, gain=1.0):
    """Hammered dulcimer: two bright, slightly beating strings."""
    decay = 2.0 * (260 / freq) ** 0.3
    return gain * pluck(freq, min(4 * decay, 5), rng, decay=decay, bright=0.85,
                        harmonics=14, inharm=2.5e-4, pos=0.09, hdecay=0.45,
                        click=0.06, detune=2.5)


def bell(freq, rng, partials, beat=0.7, attack=0.002, length=None):
    length = length or max(d for _, _, d in partials) * 5
    n = int(length * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for r, a, d in partials:
        f = freq * r
        if f > 15000:
            continue
        b = beat * rng.uniform(0.6, 1.4) * np.sqrt(r)
        y += a * np.exp(-t / d) * 0.5 * (np.sin(TAU * f * t + rng.uniform(0, TAU)) +
                                         np.sin(TAU * (f + b) * t + rng.uniform(0, TAU)))
    y *= 1 - np.exp(-t / attack)
    y[-int(0.05 * SR):] *= np.linspace(1, 0, int(0.05 * SR))
    return y


def singing_bowl(freq, rng):
    return bell(freq, rng, [(1, 1, 9), (2.74, 0.45, 5), (5.06, 0.22, 3), (8.1, 0.1, 1.8)],
                beat=1.1, attack=0.03, length=30)


def temple_bell(freq, rng):
    return bell(freq, rng, [(0.5, 0.6, 12), (1, 1, 7), (1.19, 0.4, 5), (1.5, 0.35, 4),
                            (2, 0.3, 3), (2.52, 0.15, 2), (3.01, 0.08, 1.4)],
                beat=0.5, attack=0.004, length=40)


def chime(freq, rng):
    return bell(freq, rng, [(1, 1, 1.8), (2.76, 0.35, 0.9), (5.4, 0.15, 0.5)],
                beat=2.0, attack=0.001, length=6)


def frame_drum(rng):
    n = int(1.2 * SR)
    t = np.arange(n) / SR
    f = 58 + 45 * np.exp(-t / 0.035)
    body = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.32)
    thump = lp(rng.standard_normal(n), 500) * np.exp(-t / 0.03) * 0.5
    return (body + thump) * (1 - np.exp(-t / 0.002))


def flute(notes, rng, kind='xiao'):
    """A legato phrase on a bamboo flute. [notes]: (start s, length s, midi).
    The xiao is low and breathy; the dizi is bright, with a buzzing membrane
    and a quicker vibrato. Returns (samples, start time)."""
    xiao = kind == 'xiao'
    t0 = notes[0][0]
    end = max(s + d for s, d, _ in notes) + 0.9
    n = int((end - t0) * SR)
    t = np.arange(n) / SR
    logf = np.full(n, np.nan)
    amp = np.zeros(n)
    vib = np.zeros(n)
    onsets = []
    for s, d, m in notes:
        a, b = int((s - t0) * SR), min(n, int((s - t0 + d) * SR))
        logf[a:] = np.log(hz(m))
        x = np.linspace(0, 1, b - a)
        amp[a:b] = 0.78 + 0.22 * np.sin(np.pi * x) if d > 0.8 else 0.9
        if not xiao:  # tongued: a small breath between notes
            amp[max(a, b - int(0.035 * SR)):b] *= 0.5
        vib[a:b] = np.clip((x * d - 0.3) / 0.7, 0, 1)
        onsets.append(a)
    logf[np.isnan(logf)] = np.log(hz(notes[0][2]))
    base = logf[0]
    logf = sosfilt(butter(1, 4.5 if xiao else 10, fs=SR, output='sos'), logf - base) + base
    rate, depth = (4.8, 0.0055) if xiao else (5.6, 0.009)
    f = np.exp(logf) * (1 + depth * vib * np.sin(TAU * rate * t + rng.uniform(0, TAU)))
    amp = np.clip(sosfiltfilt(butter(2, 3.2 if xiao else 7, fs=SR, output='sos'), amp), 0, None)
    phase = TAU * np.cumsum(f) / SR
    harms = [1, 0.16, 0.07, 0.03] if xiao else [1, 0.33, 0.2, 0.12, 0.08, 0.05, 0.035, 0.025]
    tone = sum(h * np.sin((k + 1) * phase) for k, h in enumerate(harms))
    nz = rng.standard_normal(n)
    breath = bp(nz, 300, 2200) * (0.5 + 0.5 * np.sin(phase))
    air = hp(nz, 4500)
    y = tone + (0.11 if xiao else 0.06) * breath + (0.012 if xiao else 0.01) * air
    if not xiao:  # the dimo membrane's buzz, louder when played harder
        y += 0.08 * hp(np.tanh(4 * tone), 2200) * amp
    y *= amp
    for a in onsets:  # the chiff of each note's start
        m = min(int(0.05 * SR), n - a)
        y[a:a + m] += (0.12 if xiao else 0.25) * bp(rng.standard_normal(m), 1200, 6000) * np.exp(-np.arange(m) / (0.012 * SR))
    return y / 1.3, t0


def melody(rng, pool, start, count, home_pcs):
    """A pentatonic line that mostly steps, sometimes leaps, and ends home."""
    i = pool.index(snap(pool, start))
    out = []
    for _ in range(count):
        out.append(pool[i])
        i = int(np.clip(i + rng.choice([-3, -2, -1, 0, 1, 2, 3], p=[.05, .13, .3, .04, .3, .13, .05]), 0, len(pool) - 1))
    out[-1] = snap(pool, out[-1], home_pcs)
    return out


# ------------------------------------------------------------- the tracks --

def track_box():
    """Bamboo Grove (D): guzheng over a soft drone, wind in the leaves.
    Steady and even, like the four equal sides of box breathing."""
    beat, bars = 0.9, 42
    T = Track(beat * 4 * bars, seed=11)
    r = T.rng
    G = 2  # D gong
    low = penta(G, 38, 74)
    high = penta(G, 62, 88)
    roots = [50, 47, 52, 45]  # D3, B2, E3, A2: two bars each
    for bar in range(bars):
        root = roots[(bar // 2) % 4]
        chord = [root, snap(low, root + 7), root + 12, snap(low, root + 16)]
        edge = bar < 4 or bar >= bars - 4
        for e, ci in enumerate([0, 1, 2, 1, 3, 2, 1, 2]):
            if edge and e % 2:
                continue
            if not edge and e in (5,) and r.random() < 0.5:
                continue
            at = (bar * 4 + e * 0.5) * beat + r.normal(0, 0.008)
            vel = (0.85 if e == 0 else 0.6 if e % 2 == 0 else 0.45) * r.uniform(0.85, 1)
            T.add(guzheng(hz(chord[ci]), r), at, pan=-0.3, gain=0.24 * vel, send=0.25)
    # The melody: four-bar phrases with ornaments; a glissando opens a section.
    for block in range(4, bars - 4, 4):
        if block in (4, 20):
            start = block * 4 * beat - 0.55
            for k, m in enumerate(penta(G, 62, 86)):
                T.add(guzheng(hz(m), r), start + k * 0.04, pan=0.35 - k * 0.04,
                      gain=0.09 * (0.5 + k / 30), send=0.35)
        if r.random() < 0.2:
            continue
        beats_left = 12 + r.integers(0, 3)
        durs = []
        while sum(durs) < beats_left:
            durs.append(r.choice([0.5, 1, 1, 1.5, 2, 3], p=[.12, .3, .2, .14, .16, .08]))
        notes = melody(r, high, r.choice([69, 74, 78]), len(durs), {2, 9})
        at = block * 4 * beat
        for m, d in zip(notes, durs):
            orn = None
            if d >= 2 and r.random() < 0.6:
                orn = 'press'
            elif r.random() < 0.18:
                orn = 'rise'
            elif d >= 1.5 and r.random() < 0.15:
                orn = 'fall'
            T.add(guzheng(hz(m), r, orn), at + r.normal(0, 0.01), pan=0.25,
                  gain=0.36 * r.uniform(0.85, 1), send=0.32)
            at += d * beat
    t = T.t()
    drone = sum(a * np.sin(TAU * T.cyc(hz(m)) * t) for m, a in [(38, 1), (45, 0.55), (50, 0.3)])
    drone *= 0.75 + 0.25 * T.lfo(0.03)
    T.bed(drone, drone, gain=0.05, send=0.2)
    leaves = [T.noise(1800, 7000, -0.4) * (0.6 + 0.4 * T.lfo(0.05)) for _ in range(2)]
    T.bed(*leaves, gain=0.012, send=0.1)
    return T.render('box', rt60=2.8)


def track_478():
    """Moonlit Lake (A, yu mode): a low xiao flute over a warm pad and
    lapping water. Slow and sparse, for long exhales."""
    T = Track(156, seed=22)
    r = T.rng
    pool = penta(0, 55, 76)
    at = 2.0
    while at < T.seconds - 10:
        notes, s = [], at
        for m in melody(r, pool, r.choice([64, 69, 72]), r.integers(3, 6), {9, 4}):
            d = r.uniform(1.4, 4.2)
            notes.append((s, d, m))
            s += d
        y, t0 = flute(notes, r, 'xiao')
        T.add(y, t0, pan=r.uniform(-0.15, 0.15), gain=0.3, send=0.5)
        at = s + r.uniform(4, 9)
    t = T.t()
    for m, a, rate in [(45, 1, 0.021), (52, 0.7, 0.034), (57, 0.45, 0.027), (60, 0.25, 0.04), (64, 0.15, 0.05)]:
        f = T.cyc(hz(m))
        tone = np.sin(TAU * f * t) + 0.08 * np.sin(TAU * 2 * f * t)
        sw = 0.6 + 0.4 * T.lfo(rate)
        pan = r.uniform(-0.4, 0.4)
        T.bed(tone * sw * np.cos((pan + 1) * np.pi / 4), tone * sw * np.sin((pan + 1) * np.pi / 4),
              gain=0.04 * a, send=0.4)
    water = [T.noise(120, 900, -0.6) * np.clip(0.45 + 0.55 * T.lfo(0.11), 0.05, None) for _ in range(2)]
    T.bed(*water, gain=0.02, send=0.15)
    at = 1.0
    while at < T.seconds:  # an occasional drop on the water
        n = int(0.12 * SR)
        tt = np.arange(n) / SR
        f0 = r.uniform(700, 1100)
        drop = np.sin(TAU * np.cumsum(f0 * (1 + 1.2 * (1 - np.exp(-tt / 0.03)))) / SR) * np.exp(-tt / 0.035)
        T.add(drop, at, pan=r.uniform(-0.8, 0.8), gain=0.03, send=0.5)
        at += r.uniform(3, 11)
    return T.render('478', rt60=4.6, damp=0.65)


def track_sigh():
    """Temple Bells (F): singing bowls, a deep bronze bell and wind chimes
    over a low hum. No pulse at all; a quick reset."""
    T = Track(144, seed=33)
    r = T.rng
    bowls = [53, 60, 57, 62, 65]
    at, k = 0.5, 0
    while at < T.seconds - 2:
        T.add(singing_bowl(hz(bowls[k % len(bowls)]), r), at, pan=r.uniform(-0.35, 0.35),
              gain=0.3 * r.uniform(0.8, 1), send=0.35)
        at += r.uniform(11, 16)
        k += 1
    for at in (6.0, 54.0, 102.0):
        T.add(temple_bell(hz(41), r), at, pan=0.0, gain=0.3, send=0.45)
    chimes = penta(5, 84, 101)
    at = 3.0
    while at < T.seconds - 2:
        for _ in range(r.integers(2, 7)):
            T.add(chime(hz(r.choice(chimes)), r), at + r.uniform(0, 1.6),
                  pan=r.uniform(-0.9, 0.9), gain=0.05 * r.uniform(0.4, 1), send=0.5)
        at += r.uniform(5, 10)
    t = T.t()
    hum = np.zeros(T.L)
    for m, a in [(29, 1), (36, 0.6), (41, 0.35)]:
        f = T.cyc(hz(m))
        hum += a * (np.sin(TAU * f * t) + np.sin(TAU * T.cyc(f + 0.25) * t)) / 2
    hum *= 0.7 + 0.3 * T.lfo(0.025)
    T.bed(hum, hum, gain=0.06, send=0.25)
    breeze = [T.noise(300, 3000, -0.8) * np.clip(0.5 + 0.5 * T.lfo(0.04), 0.05, None) for _ in range(2)]
    T.bed(*breeze, gain=0.008, send=0.2)
    return T.render('sigh', rt60=5.0, damp=0.5)


def track_bodyscan():
    """Mountain Stream (G): guqin with long slides and glassy harmonics,
    beside running water and the odd bird. Unhurried, for scanning the body."""
    T = Track(168, seed=44)
    r = T.rng
    low = penta(7, 43, 67)
    high = penta(7, 67, 91)
    at, k = 1.5, 0
    while at < T.seconds - 8:
        if k % 3 == 2:  # a phrase of harmonics
            for m in melody(r, high, r.choice([74, 79, 83]), r.integers(3, 6), {7, 2}):
                T.add(fanyin(hz(m), r), at, pan=r.uniform(-0.3, 0.3), gain=0.17, send=0.45)
                at += r.choice([0.6, 0.9, 1.2, 1.8])
        else:
            notes = melody(r, low, r.choice([50, 55, 59]), r.integers(3, 6), {7, 2})
            for i, m in enumerate(notes):
                d = r.uniform(1.4, 3.4)
                slide = None
                if i + 1 < len(notes) and r.random() < 0.35:
                    slide = hz(notes[i + 1])
                T.add(guqin(hz(m), r, slide_to=slide, slide_at=min(0.9, d * 0.45),
                            vib=slide is None and r.random() < 0.45),
                      at, pan=-0.1, gain=0.5 * r.uniform(0.85, 1), send=0.3)
                at += d
        at += r.uniform(3, 7)
        k += 1
    flow = [T.noise(300, 3500, -0.9) * (0.7 + 0.15 * T.noise(2, 9)) for _ in range(2)]
    T.bed(*flow, gain=0.007, send=0.1)
    at = 0.0
    while at < T.seconds:  # bubbles
        n = int(0.05 * SR)
        tt = np.arange(n) / SR
        f0 = r.uniform(500, 1400)
        b = np.sin(TAU * np.cumsum(f0 * (1 + 0.8 * tt / 0.05)) / SR) * np.sin(np.pi * tt / 0.05)
        T.add(b, at, pan=r.uniform(-0.7, 0.7), gain=0.012 * r.uniform(0.3, 1), send=0.1)
        at += r.exponential(0.35)
    at = 7.0
    while at < T.seconds:  # a distant bird
        f_hi = r.uniform(3200, 4600)
        for c in range(r.integers(2, 5)):
            n = int(r.uniform(0.06, 0.12) * SR)
            tt = np.arange(n) / SR
            f = f_hi * (1 - 0.25 * tt / tt[-1]) if r.random() < 0.6 else f_hi * (0.8 + 0.25 * tt / tt[-1])
            chirp = np.sin(TAU * np.cumsum(f) / SR) * np.sin(np.pi * tt / tt[-1]) ** 2
            T.add(chirp, at + c * r.uniform(0.13, 0.2), pan=r.choice([-0.75, 0.75]), gain=0.012, send=0.5)
        at += r.uniform(10, 22)
    return T.render('bodyscan', rt60=3.2, damp=0.6)


def track_visualise():
    """Rising Sun (C): a bright dizi melody over a rolling yangqin, a sheng
    chord and a soft heartbeat drum. Builds, then settles: race-day focus."""
    beat, bars = 0.9375, 40
    T = Track(beat * 4 * bars, seed=55)
    r = T.rng
    mid = penta(0, 43, 79)
    lead = penta(0, 67, 91)
    roots = [48, 45, 50, 43]  # C3, A2, D3, G2
    for bar in range(bars):
        root = roots[(bar // 2) % 4]
        chord = [root, snap(mid, root + 7), root + 12, snap(mid, root + 16), snap(mid, root + 19)]
        thin = bar < 6 or bar >= bars - 6
        for e, ci in enumerate([0, 2, 1, 3, 4, 3, 1, 2]):
            if thin and e in (1, 3, 5, 7):
                continue
            at = (bar * 4 + e * 0.5) * beat + r.normal(0, 0.006)
            vel = (0.9 if e == 0 else 0.6) * r.uniform(0.85, 1)
            T.add(yangqin(hz(chord[ci]), r), at, pan=-0.35 if ci % 2 else -0.1, gain=0.2 * vel, send=0.25)
        if bar % 4 == 3 and not thin:  # a tremolo roll into the next phrase
            top = chord[3] + 12
            for k in range(14):
                T.add(yangqin(hz(top), r), (bar * 4 + 3) * beat + k * 0.067, pan=0.1,
                      gain=0.06 * (0.6 + 0.4 * k / 14) * (0.8 if k % 2 else 1), send=0.3)
        if 6 <= bar < bars - 6:
            for b, g in [(0, 1.0), (0.4, 0.45), (2, 0.6)]:
                T.add(frame_drum(r), (bar * 4 + b) * beat, pan=0.0, gain=0.22 * g, send=0.15)
        # The sheng holds each chord.
        if bar % 2 == 0:
            n = int(beat * 8.6 * SR)
            tt = np.arange(n) / SR
            env = smooth(tt, 0, 1.2) * (1 - smooth(tt, beat * 7.2, beat * 8.6))
            pad = np.zeros(n)
            for m in (chord[0] + 12, chord[1] + 12, chord[2] + 12):
                for cents in (-3, 3):
                    ph = TAU * hz(m) * 2 ** (cents / 1200) * tt
                    pad += sum(np.exp(-k / 4) / k * (1 if k % 2 else 0.6) * np.sin(k * ph) for k in range(1, 9))
            T.add(pad * env, bar * 4 * beat, pan=0.2, gain=0.018, send=0.4)
    for block in range(8, bars - 8, 4):
        beats_left = 11
        durs = []
        while sum(durs) < beats_left:
            durs.append(r.choice([0.5, 1, 1.5, 2, 3], p=[.22, .32, .16, .2, .1]))
        ms = melody(r, lead, r.choice([72, 76, 79]), len(durs), {0, 7})
        notes, s = [], block * 4 * beat
        for m, d in zip(ms, durs):
            if d >= 1.5 and r.random() < 0.3:  # a grace note from above
                up = lead[min(lead.index(m) + 1, len(lead) - 1)]
                notes.append((s, 0.07, up))
                notes.append((s + 0.07, d * beat - 0.07, m))
            else:
                notes.append((s, d * beat, m))
            s += d * beat
        y, t0 = flute(notes, r, 'dizi')
        T.add(y, t0, pan=0.2, gain=0.24, send=0.35)
    return T.render('visualise', rt60=2.5, damp=0.55)


TRACKS = {
    'box': track_box,
    '478': track_478,
    'sigh': track_sigh,
    'bodyscan': track_bodyscan,
    'visualise': track_visualise,
}

if __name__ == '__main__':
    for name in sys.argv[1:] or TRACKS:
        print(name)
        TRACKS[name]()
