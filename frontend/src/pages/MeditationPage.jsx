import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import AthleteShell from '../components/common/AthleteShell';
import ParentShell from '../components/common/ParentShell';
import CoachSidebar from '../components/squad/CoachSidebar';
import Title from '../components/motion/Title';
import { EXERCISES, MOMENTS, lengthOf, secondsOf, stepName, suggest } from '../components/mind/exercises';
import { createAmbientAudio, speakPhase } from '../components/mind/sound';
import MindVisual from '../components/mind/visuals';
import { useLive } from '../data';
import { homeForRole, isGymAcademy } from '../homeRoutes';
import { requireTrial } from '../utils/trialUtils';

const clock = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;

/** The same menu round the page that everyone has on their other pages. */
function Frame({ role, children }) {
    if (role === 'athlete') return <AthleteShell current="meditate">{children}</AthleteShell>;
    if (role === 'parent') return <ParentShell current="meditate">{children}</ParentShell>;
    const gym = isGymAcademy();
    return (
        <div className="min-h-screen bg-gray-900 text-white lg:flex">
            {!gym && role === 'coach' && <CoachSidebar />}
            <div className="flex-1 min-w-0 p-4 md:p-8"><div className="page-enter max-w-[1480px] mx-auto">{children}</div></div>
        </div>
    );
}

/** The rhythm of an exercise as one bar, each part as long as it lasts. */
function Rhythm({ ex }) {
    return (
        <div aria-hidden="true">
            <div className="flex gap-1 h-2">
                {ex.phases.map((p, i) => <span key={i} className="rounded-full" style={{ flexGrow: p.duration, flexBasis: 0, backgroundColor: p.color, opacity: 0.85 }} />)}
            </div>
            {!ex.voice && (
                <div className="flex gap-1 mt-1.5">
                    {ex.phases.map((p, i) => (
                        <span key={i} className="text-[11px] font-bold text-gray-400 whitespace-nowrap overflow-hidden" style={{ flexGrow: p.duration, flexBasis: 0 }}>
                            {p.duration > 2 && `${p.label.replace(/ deeply|Long /gi, '').replace(/^e/, 'E')} ${p.duration}`}
                        </span>
                    ))}
                </div>
            )}
        </div>
    );
}

const Switch = ({ on, onChange, children }) => (
    <button type="button" role="switch" aria-checked={on} onClick={() => onChange(!on)} className="flex items-center justify-between gap-4 w-full text-sm font-bold text-gray-200">
        {children}
        <span className={`w-10 h-6 rounded-full p-0.5 transition-colors ${on ? 'bg-indigo-500' : 'bg-gray-600'}`}>
            <span className="block w-5 h-5 rounded-full bg-white transition-transform" style={{ transform: on ? 'translateX(16px)' : 'none' }} />
        </span>
    </button>
);

export default function MeditationPage() {
    const navigate = useNavigate();
    const role = localStorage.getItem('role');
    const mine = role === 'athlete' ? localStorage.getItem('athleteName') : role === 'parent' ? localStorage.getItem('parentChildName') : '';
    const past = useLive(mine && `/wellness/history/${encodeURIComponent(mine)}`,
        { academy_id: localStorage.getItem('academyId') || '', ...(isGymAcademy() && { days: 30 }) }, { fresh: 60000 });
    const latest = (past.data?.history || []).find((c) => !c.logged_by);
    const [first, second] = suggest(latest);

    const [moment, setMoment] = useState('all');
    const [ex, setEx] = useState(null);
    const [sec, setSec] = useState(0);
    const [paused, setPaused] = useState(false);
    const [music, setMusic] = useState(true);
    const [voice, setVoice] = useState(true);
    const [volume, setVolume] = useState(0.6);
    const audio = useRef(null);

    // ── Sound ────────────────────────────────────────────────────────────────
    const quiet = useCallback(() => {
        window.speechSynthesis?.cancel();
        const a = audio.current;
        audio.current = null;
        if (!a) return;
        try { a.fadeOut(); } catch { /* already closed */ }
        setTimeout(() => a.stop(), 2500);
    }, []);
    useEffect(() => { window.speechSynthesis?.getVoices(); return quiet; }, [quiet]); // leaving the page stops it
    useEffect(() => { try { audio.current?.setVolume(music && !paused ? volume : 0); } catch { /* no sound */ } }, [volume, music, paused]);

    // ── Where we are, worked out from the seconds gone ───────────────────────
    const total = ex ? secondsOf(ex) : 0;
    const perRound = ex ? total / ex.rounds : 1;
    const done = !!ex && sec >= total;
    const round = Math.min(Math.floor(sec / perRound), (ex?.rounds || 1) - 1);
    let left = sec - round * perRound;
    let at = 0;
    while (ex && at < ex.phases.length - 1 && left >= ex.phases[at].duration) { left -= ex.phases[at].duration; at += 1; }
    const phase = ex?.phases[at];
    const step = round * 100 + at;

    useEffect(() => {
        if (!ex || paused || done) return undefined;
        const iv = setInterval(() => setSec((s) => s + 1), 1000);
        return () => clearInterval(iv);
    }, [ex, paused, done]);
    useEffect(() => { if (done) quiet(); }, [done, quiet]);
    useEffect(() => {
        if (ex?.voice && !done) speakPhase(ex.phases[at].label, voice);
        // Said once when a part begins, and again if the voice is switched on.
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [ex, step, voice]);

    const start = (next) => {
        if (!requireTrial()) return;
        quiet();
        setEx(next);
        setSec(0);
        setPaused(false);
        window.scrollTo(0, 0);
        if (!music) return;
        try {
            audio.current = createAmbientAudio();
            audio.current.setVolume(volume);
        } catch { audio.current = null; }
    };
    const stop = () => { quiet(); setEx(null); };
    const pause = () => {
        setPaused((p) => {
            if (p) window.speechSynthesis?.resume(); else window.speechSynthesis?.pause();
            return !p;
        });
    };

    const sound = (
        <div className="space-y-4">
            <Switch on={music} onChange={setMusic}>Calm music</Switch>
            {music && <input type="range" min="0" max="1" step="0.05" value={volume} aria-label="Music volume" onChange={(e) => setVolume(parseFloat(e.target.value))} className="w-full accent-indigo-500" />}
            <Switch on={voice} onChange={(v) => { if (!v) window.speechSynthesis?.cancel(); setVoice(v); }}>Spoken guidance</Switch>
        </div>
    );

    // ── During an exercise ───────────────────────────────────────────────────
    if (ex) return (
        <Frame role={role}>
            <div className="flex justify-between items-center gap-4 mb-6 flex-wrap">
                <div>
                    <h1 className="text-3xl md:text-4xl font-black tracking-tight">{ex.name}</h1>
                    <p className="text-gray-400 text-sm mt-1">{done ? 'Finished' : ex.rounds > 1 ? `Round ${round + 1} of ${ex.rounds}` : `Part ${at + 1} of ${ex.phases.length}`}</p>
                </div>
                <button type="button" onClick={stop} className="border border-gray-600 text-gray-300 hover:text-white hover:border-gray-400 px-5 py-2.5 rounded-xl text-sm font-bold transition">{done ? 'All exercises' : 'End'}</button>
            </div>
            <div className="grid lg:grid-cols-[1fr_340px] gap-6 items-start">
                <div className="bg-gray-800 border border-gray-700 rounded-2xl overflow-hidden">
                    <div className="h-1.5 bg-gray-900"><div className="h-full transition-all duration-1000 ease-linear" style={{ width: `${Math.min(100, (sec / total) * 100)}%`, backgroundColor: ex.accentColor }} /></div>
                    {done ? (
                        <div className="min-h-[440px] flex flex-col items-center justify-center text-center p-8">
                            <Title as="h2" className="text-4xl font-black tracking-tight mb-2">Well done</Title>
                            <p className="text-gray-400 mb-8">{ex.rounds > 1 ? `${ex.rounds} rounds` : 'The whole exercise'}, {lengthOf(ex)}.</p>
                            <div className="flex gap-3 flex-wrap justify-center">
                                <button type="button" onClick={() => start(ex)} className="bg-indigo-600 hover:bg-indigo-500 text-white px-6 py-3 rounded-xl font-bold text-sm transition">Once more</button>
                                <button type="button" onClick={() => navigate(homeForRole(role))} className="border border-gray-600 text-gray-300 hover:text-white px-6 py-3 rounded-xl font-bold text-sm transition">{role === 'parent' ? 'Back to overview' : 'Back to dashboard'}</button>
                            </div>
                        </div>
                    ) : (
                        <div className="min-h-[440px] flex flex-col items-center justify-center p-6" style={{ background: `radial-gradient(closest-side, ${ex.accentColor}1f, transparent)` }}>
                            <div className="w-full md:my-12 md:scale-125 origin-center">
                                <MindVisual id={ex.id} phaseIndex={at} secondsLeft={Math.max(1, phase.duration - left)} currentPhase={phase} totalPhaseDuration={phase.duration} running={!paused} />
                            </div>
                            <p className={`font-black text-center mt-4 max-w-2xl ${ex.voice ? 'text-lg leading-relaxed text-gray-200' : 'text-3xl'}`} aria-live="polite">{phase.label}</p>
                            <div className="flex items-center gap-4 mt-6">
                                <button type="button" onClick={pause} className="bg-indigo-600 hover:bg-indigo-500 text-white px-8 py-3 rounded-xl font-bold text-sm transition">{paused ? 'Go on' : 'Pause'}</button>
                                <span className="text-gray-400 text-sm font-bold tabular-nums">{clock(Math.max(0, total - sec))} left</span>
                            </div>
                        </div>
                    )}
                </div>
                <div className="space-y-6">
                    <div className="bg-gray-800 border border-gray-700 rounded-2xl p-6">
                        <h2 className="text-white font-black mb-4">{ex.rounds > 1 ? 'Each round' : 'The parts'}</h2>
                        <ol className="space-y-1">
                            {ex.phases.map((p, i) => {
                                const now = !done && i === at;
                                return (
                                    <li key={i} aria-current={now ? 'step' : undefined} className={`flex items-center gap-3 rounded-xl px-3 py-2 text-sm transition-colors ${now ? 'bg-gray-700/70 text-white font-bold' : 'text-gray-400'}`}>
                                        <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ backgroundColor: p.color, opacity: now ? 1 : 0.35 }} />
                                        {stepName(ex, i)}<span className="ml-auto tabular-nums">{p.duration} s</span>
                                    </li>
                                );
                            })}
                        </ol>
                    </div>
                    <div className="bg-gray-800 border border-gray-700 rounded-2xl p-6">{sound}</div>
                </div>
            </div>
        </Frame>
    );

    // ── Choosing one ─────────────────────────────────────────────────────────
    const shown = EXERCISES.filter((e) => moment === 'all' || e.moment === moment);
    const who = role === 'parent' ? (mine || '').split(' ')[0] : '';
    return (
        <Frame role={role}>
            {role === 'coach' && <button type="button" onClick={() => navigate(homeForRole(role))} className="text-gray-400 hover:text-white text-sm font-bold mb-4 transition">← Dashboard</button>}
            <div className="mb-8">
                <Title className="text-3xl md:text-5xl font-black tracking-tight">{role === 'parent' ? 'Calm and sleep' : 'Mental performance'}</Title>
                <p className="text-gray-400 text-sm md:text-base mt-2">{role === 'parent' ? `Short guided exercises to do with ${who || 'your child'} at home.` : 'Short guided exercises for your breathing and focus.'}</p>
            </div>

            <div className="grid lg:grid-cols-[1fr_340px] gap-6 mb-10">
                <div className="glow relative overflow-hidden bg-gray-800 border border-gray-700 rounded-2xl p-6 md:p-8 flex flex-col md:flex-row md:items-center gap-8" style={{ backgroundImage: `radial-gradient(60% 120% at 100% 0%, ${first.accentColor}33, transparent)` }}>
                    <div className="flex-1 min-w-0">
                        <p className="text-indigo-300 text-sm font-bold mb-2">{latest ? (who ? `Fits ${who}'s last check-in` : 'Fits your last check-in') : 'A good one to start with'}</p>
                        <h2 className="text-3xl md:text-4xl font-black tracking-tight mb-2">{first.name}</h2>
                        <p className="text-gray-300 leading-relaxed max-w-xl">{first.description}</p>
                        {latest && (
                            <p className="text-gray-400 text-sm mt-3">
                                Sleep {latest.sleep}/10, energy {latest.energy}/10, soreness {latest.soreness}/10, mood {latest.mood}/10.
                            </p>
                        )}
                        <div className="flex gap-3 mt-6 flex-wrap">
                            <button type="button" onClick={() => start(first)} className="bg-indigo-600 hover:bg-indigo-500 text-white px-7 py-3.5 rounded-xl font-black text-sm transition">Start, {lengthOf(first)}</button>
                            <button type="button" onClick={() => start(second)} className="border border-gray-600 text-gray-200 hover:border-gray-400 px-6 py-3.5 rounded-xl font-bold text-sm transition">Or {second.name}</button>
                        </div>
                    </div>
                    <div className="mind-orb self-center" style={{ '--tone': first.accentColor }} aria-hidden="true"><i /><i /><i /></div>
                </div>
                <div className="bg-gray-800 border border-gray-700 rounded-2xl p-6">
                    <h2 className="text-white font-black mb-5">Sound</h2>
                    {sound}
                    <p className="text-gray-400 text-sm leading-relaxed mt-5">Body Scan and Visualisation are spoken, so you can close your eyes.</p>
                </div>
            </div>

            <div className="flex items-center justify-between gap-4 mb-5 flex-wrap">
                <h2 className="text-2xl font-black tracking-tight">All exercises</h2>
                <div role="group" aria-label="When" className="flex gap-1.5 flex-wrap">
                    {MOMENTS.map(([key, label]) => (
                        <button key={key} type="button" aria-pressed={moment === key} onClick={() => setMoment(key)}
                            className={`px-4 py-2 rounded-xl text-sm font-bold transition ${moment === key ? 'bg-indigo-600 text-white' : 'bg-gray-800 text-gray-400 hover:text-white'}`}>{label}</button>
                    ))}
                </div>
            </div>
            <div className={`stagger grid sm:grid-cols-2 gap-5 ${shown.length === 5 ? 'xl:grid-cols-6' : 'xl:grid-cols-3'}`} key={moment}>
                {shown.map((e, i) => (
                    <button key={e.id} type="button" onClick={() => start(e)}
                        className={`lift glow group text-left bg-gray-800 border border-gray-700 hover:border-gray-500 rounded-2xl p-6 flex flex-col ${shown.length === 5 ? (i < 3 ? 'xl:col-span-2' : 'xl:col-span-3') : ''}`}>
                        <span className="flex items-start justify-between gap-4 mb-3">
                            <span className="text-xl font-black text-white leading-tight">{e.name}</span>
                            <span className="text-gray-300 text-sm font-bold whitespace-nowrap">{lengthOf(e)}</span>
                        </span>
                        <span className="text-gray-400 text-sm leading-relaxed mb-5">{e.description}</span>
                        <span className="block mt-auto"><Rhythm ex={e} /></span>
                        <span className="flex items-end justify-between gap-3 mt-5 pt-4 border-t border-gray-700">
                            <span className="text-gray-400 text-sm">{e.when}</span>
                            <span className="text-sm font-black text-white rounded-xl px-4 py-2 shrink-0" style={{ backgroundColor: e.accentColor }}>Start</span>
                        </span>
                    </button>
                ))}
            </div>
        </Frame>
    );
}
