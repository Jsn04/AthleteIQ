// ── Web Audio ─────────────────────────────────────────────────────────────────
export function createAmbientAudio() {
    const ctx = new (window.AudioContext || window.webkitAudioContext)();
    const masterGain = ctx.createGain();
    masterGain.gain.setValueAtTime(0, ctx.currentTime);
    masterGain.connect(ctx.destination);

    // Convolver for reverb feel
    const bufferSize = ctx.sampleRate * 3;
    const impulse = ctx.createBuffer(2, bufferSize, ctx.sampleRate);
    for (let c = 0; c < 2; c++) {
        const ch = impulse.getChannelData(c);
        for (let i = 0; i < bufferSize; i++) {
            ch[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / bufferSize, 2.5);
        }
    }
    const convolver = ctx.createConvolver();
    convolver.buffer = impulse;
    const reverbGain = ctx.createGain();
    reverbGain.gain.setValueAtTime(0.35, ctx.currentTime);
    convolver.connect(reverbGain);
    reverbGain.connect(masterGain);

    // Soft low-pass filter on master
    const masterFilter = ctx.createBiquadFilter();
    masterFilter.type = 'lowpass';
    masterFilter.frequency.setValueAtTime(1200, ctx.currentTime);
    masterFilter.connect(masterGain);

    // Pads: triangle waves (softer than sine) at pentatonic-ish intervals
    const pads = [
        { freq: 130.8, gain: 0.10, lfoRate: 0.05, lfoDepth: 0.8 }, // C3
        { freq: 196.0, gain: 0.07, lfoRate: 0.04, lfoDepth: 0.6 }, // G3
        { freq: 261.6, gain: 0.06, lfoRate: 0.06, lfoDepth: 0.5 }, // C4
        { freq: 329.6, gain: 0.04, lfoRate: 0.03, lfoDepth: 0.4 }, // E4
        { freq: 392.0, gain: 0.03, lfoRate: 0.05, lfoDepth: 0.3 }, // G4
    ];

    const oscillators = pads.map(({ freq, gain, lfoRate, lfoDepth }) => {
        const osc = ctx.createOscillator();
        osc.type = 'triangle';
        osc.frequency.setValueAtTime(freq, ctx.currentTime);

        // Gentle tremolo via LFO on gain
        const lfo = ctx.createOscillator();
        lfo.type = 'sine';
        lfo.frequency.setValueAtTime(lfoRate, ctx.currentTime);
        const lfoGain = ctx.createGain();
        lfoGain.gain.setValueAtTime(lfoDepth, ctx.currentTime);
        lfo.connect(lfoGain);

        const g = ctx.createGain();
        g.gain.setValueAtTime(gain, ctx.currentTime);
        lfoGain.connect(g.gain); // tremolo modulates volume

        // Each pad goes through soft filter + dry path + reverb
        const padFilter = ctx.createBiquadFilter();
        padFilter.type = 'lowpass';
        padFilter.frequency.setValueAtTime(600 + freq * 0.8, ctx.currentTime);

        osc.connect(padFilter);
        padFilter.connect(g);
        g.connect(masterFilter);   // dry
        g.connect(convolver);       // wet (reverb)

        lfo.start();
        osc.start();
        return osc;
    });

    // Slow sub-bass pulse for depth
    const sub = ctx.createOscillator();
    sub.type = 'sine';
    sub.frequency.setValueAtTime(65.4, ctx.currentTime); // C2
    const subGain = ctx.createGain();
    subGain.gain.setValueAtTime(0.06, ctx.currentTime);
    sub.connect(subGain);
    subGain.connect(masterGain);
    sub.start();

    return {
        fadeOut: () => { masterGain.gain.cancelScheduledValues(ctx.currentTime); masterGain.gain.setTargetAtTime(0, ctx.currentTime, 0.6); },
        stop: () => { try { [...oscillators, sub].forEach(o => o.stop()); ctx.close(); } catch { } },
        setVolume: (v) => masterGain.gain.setTargetAtTime(v, ctx.currentTime, 0.8),
    };
}

// ── Voice guidance ────────────────────────────────────────────────────────────
export function speakPhase(text, enabled) {
    if (!enabled || !window.speechSynthesis) return;
    window.speechSynthesis.cancel();
    const utter = new SpeechSynthesisUtterance(text);
    utter.rate = 0.72;
    utter.pitch = 0.9;
    utter.volume = 1.0;
    const voices = window.speechSynthesis.getVoices();
    const preferred = voices.find(v =>
        v.name.toLowerCase().includes('samantha') ||
        v.name.toLowerCase().includes('karen') ||
        v.name.toLowerCase().includes('moira') ||
        v.name.toLowerCase().includes('victoria') ||
        v.lang === 'en-GB'
    );
    if (preferred) utter.voice = preferred;
    window.speechSynthesis.speak(utter);
}
