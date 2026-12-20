#!/usr/bin/env python3
"""Records MindLab's spoken guidance with Kokoro, an open-source neural voice
(Apache-2.0, https://huggingface.co/hexgrad/Kokoro-82M), so every phone hears
the same smooth voice, offline.

The words come straight from lib/features/mindlab/data/exercises.dart (each
voice exercise's steps), so the captions and the voice always match. Each step
becomes assets/mindlab/voice/<exercise id>_<step>.mp3, and the step's length
in exercises.dart is set to fit its recording plus a quiet pause.

Kokoro needs Python 3.10-3.12:
    uv venv -p 3.12 .kokoro && VIRTUAL_ENV=.kokoro uv pip install kokoro soundfile
    .kokoro/bin/python tool/mindlab_voice.py
Needs ffmpeg too.
"""

import math
import os
import re
import subprocess
import tempfile

import numpy as np
import soundfile as sf

from kokoro import KPipeline, pipeline as kokoro_pipeline


class _Unknown:
    """Stands in for Kokoro's espeak fallback (whose bundled library can't
    find its data on macOS). Kokoro's own dictionary covers our words; any
    it doesn't know are collected here, and the run stops so they can be
    reworded, instead of being silently skipped."""

    words = set()

    def __init__(self, british=False):
        pass

    def __call__(self, token):
        self.words.add(token.text)
        return None, None


kokoro_pipeline.espeak.EspeakFallback = _Unknown
from scipy.ndimage import minimum_filter1d, uniform_filter1d

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
DART = os.path.join(ROOT, 'lib', 'features', 'mindlab', 'data', 'exercises.dart')
OUT = os.path.join(ROOT, 'assets', 'mindlab', 'voice')
SR = 24000

VOICE = 'af_heart'  # warm, calm female voice
SPEED = 0.88  # a little slower than conversation
# Quiet time after each step's words, for the athlete to follow along.
PAUSE = {'bodyscan': 5, 'visualise': 4}

# MINDLAB_ONLY=bodyscan_2,visualise_1 re-records just those steps and leaves
# every other clip and step length alone.
ONLY = set(filter(None, os.environ.get('MINDLAB_ONLY', '').split(',')))

LITERAL = r"'(?:[^'\\]|\\.)*'|\"(?:[^\"\\]|\\.)*\""
PHASE = re.compile(r"BreathPhase\(\s*((?:(?:%s)\s*)+),\s*(\d+)," % LITERAL)


def steps(src, ident):
    """(text, seconds, span of the seconds) for each step of [ident]."""
    start = src.index(f"id: '{ident}'")
    end = src.find('\n  Exercise(', start)
    end = len(src) if end < 0 else end
    out = []
    for m in PHASE.finditer(src, start, end):
        parts = re.findall(LITERAL, m.group(1))
        text = ''.join(p[1:-1].replace("\\'", "'").replace('\\"', '"') for p in parts)
        out.append((text, int(m.group(2)), m.span(2)))
    return out


def speak(pipe, text):
    """One step, sentence by sentence, with a breath between sentences."""
    pieces = []
    for sentence in re.split(r'(?<=[.!?])\s+', text.strip()):
        audio = np.concatenate([np.asarray(a) for _, _, a in pipe(sentence, voice=VOICE, speed=SPEED)])
        audio = trim(audio)
        pause = 0.75 if len(sentence) < 28 else 0.55
        pieces += [audio, np.zeros(int(pause * SR))]
    return np.concatenate([np.zeros(int(0.25 * SR))] + pieces[:-1] + [np.zeros(int(0.3 * SR))])


def trim(x, floor=0.01):
    loud = np.flatnonzero(np.abs(x) > floor)
    if not len(loud):
        return x
    a, b = max(0, loud[0] - int(0.03 * SR)), min(len(x), loud[-1] + int(0.08 * SR))
    return x[a:b]


def master(x):
    """Clear and even on a phone speaker, and on top of the music: rumble
    cut, a presence lift where speech is understood (around 3 kHz), light
    compression so soft syllables don't sink, level set, peaks held."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    f[0] = 1e-3
    presence = 1 + (10 ** (4 / 20) - 1) * np.exp(-np.log2(f / 3000) ** 2 / 1.3)
    x = np.fft.irfft(X / np.sqrt(1 + (90 / f) ** 4) * presence, len(x))
    # 2:1 above -24 dB (relative to the loudest 30 ms), smoothed.
    env = np.sqrt(uniform_filter1d(x ** 2, int(0.03 * SR)) + 1e-12)
    thresh = env.max() * 10 ** (-24 / 20)
    x = x * np.where(env > thresh, (env / thresh) ** -0.5, 1.0)
    voiced = x[np.abs(x) > 0.01 * np.abs(x).max()]
    x *= 10 ** (-12 / 20) / np.sqrt(np.mean(voiced ** 2))
    need = np.minimum(1.0, 0.82 / np.maximum(np.abs(x), 1e-9))
    gain = uniform_filter1d(minimum_filter1d(need, int(0.01 * SR)), int(0.006 * SR))
    return x * np.minimum(gain, need)


def write_mp3(x, path):
    with tempfile.TemporaryDirectory() as d:
        wav = os.path.join(d, 'a.wav')
        sf.write(wav, x, SR, subtype='PCM_16')
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav,
                        '-c:a', 'libmp3lame', '-b:a', '64k', path], check=True)


def main():
    os.makedirs(OUT, exist_ok=True)
    pipe = KPipeline(lang_code='a', repo_id='hexgrad/Kokoro-82M')
    src = open(DART).read()
    edits = []
    for ident, pause in PAUSE.items():
        for i, (text, old, span) in enumerate(steps(src, ident)):
            if ONLY and f'{ident}_{i + 1}' not in ONLY:
                continue
            audio = master(speak(pipe, text))
            write_mp3(audio, os.path.join(OUT, f'{ident}_{i + 1}.mp3'))
            secs = math.ceil(len(audio) / SR + pause)
            print(f'{ident}_{i + 1}: {len(audio) / SR:4.1f} s of voice -> step {old} s -> {secs} s')
            edits.append((span, str(secs)))
    if _Unknown.words:
        raise SystemExit(f'Kokoro does not know: {sorted(_Unknown.words)}. Reword these.')
    for (a, b), secs in sorted(edits, reverse=True):
        src = src[:a] + secs + src[b:]
    open(DART, 'w').write(src)


if __name__ == '__main__':
    main()
