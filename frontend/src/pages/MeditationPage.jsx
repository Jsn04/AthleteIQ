import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import AthleteShell from '../components/common/AthleteShell';
import ParentShell from '../components/common/ParentShell';
import CoachShell from '../components/common/CoachShell';
import Chips from '../components/checkin/Chips';
import Title from '../components/motion/Title';
import { EXERCISES, MOMENTS, lengthOf, secondsOf, stepName, suggest } from '../components/mind/exercises';
import { createAmbientAudio, speakPhase } from '../components/mind/sound';
import MindVisual from '../components/mind/visuals';
import Panel from '../components/common/Panel';
import { Arrow } from './landing/Form';
import { useLive } from '../data';
import { homeForRole } from '../homeRoutes';
import { requireTrial } from '../utils/trialUtils';

const clock = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;

/** The same menu round the page that everyone has on their other pages. */
function Frame({ role, children }) {
    if (role === 'athlete') return <AthleteShell current="meditate">{children}</AthleteShell>;
    if (role === 'parent') return <ParentShell current="meditate">{children}</ParentShell>;
    if (role === 'coach') return <CoachShell current="meditate"><div className="page-enter max-w-[1480px] mx-auto">{children}</div></CoachShell>;
    return <div className="front app min-h-screen bg-paper text-ink px-5 py-6 md:px-12"><div className="page-enter max-w-[1480px] mx-auto">{children}</div></div>;
}

const partName = (p) => p.label.replace(/ deeply|Long /gi, '').replace(/^e/, 'E');
const SHADE = (label) => (/^Hold/.test(label) ? 'bg-edge' : /exhale/i.test(label) ? 'bg-soft' : 'bg-ink');

/** The rhythm of an exercise as one bar, each part as long as it lasts. */
function Rhythm({ ex }) {
    return (
        <span className="block" aria-hidden="true">
            <span className="flex gap-1 h-2">
                {ex.phases.map((p, i) => <span key={i} className={`rounded-full ${ex.voice ? 'bg-edge' : SHADE(p.label)}`} style={{ flexGrow: p.duration, flexBasis: 0 }} />)}
            </span>
            {!ex.voice && (
                <span className="flex gap-1 mt-1">
                    {ex.phases.map((p, i) => <span key={i} className="t-label text-soft whitespace-nowrap overflow-hidden" style={{ flexGrow: p.duration, flexBasis: 0 }}>{p.duration > 2 && `${partName(p)} ${p.duration}`}</span>)}
                </span>
            )}
        </span>
    );
}

const Switch = ({ on, onChange, children }) => (
    <button type="button" role="switch" aria-checked={on} onClick={() => onChange(!on)} className="flex items-center justify-between gap-4 w-full min-h-[44px] font-semibold text-left">
        {children}
        <span className={`w-12 h-7 rounded-full p-1 transition-colors ${on ? 'bg-accent' : 'bg-edge'}`}>
            <span className="block w-5 h-5 rounded-full bg-on transition-transform" style={{ transform: on ? 'translateX(20px)' : 'none' }} />
        </span>
    </button>
);

export default function MeditationPage() {
    const navigate = useNavigate();
    const role = localStorage.getItem('role');
    const mine = role === 'athlete' ? localStorage.getItem('athleteName') : role === 'parent' ? localStorage.getItem('parentChildName') : '';
    const past = useLive(mine && `/wellness/history/${encodeURIComponent(mine)}`,
        { academy_id: localStorage.getItem('academyId') || '', days: 30 }, { fresh: 60000 });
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
        <div className="space-y-2">
            <Switch on={music} onChange={setMusic}>Calm music</Switch>
            {music && <input type="range" min="0" max="1" step="0.05" value={volume} aria-label="Music volume" onChange={(e) => setVolume(parseFloat(e.target.value))} className="w-full accent-[rgb(var(--accent))]" />}
            <Switch on={voice} onChange={(v) => { if (!v) window.speechSynthesis?.cancel(); setVoice(v); }}>Spoken guidance</Switch>
        </div>
    );

    // ── During an exercise ───────────────────────────────────────────────────
    if (ex) return (
        <Frame role={role}>
            <header className="flex justify-between items-start gap-6 mb-6">
                <div>
                    <h1 className="t-title">{ex.name}</h1>
                    <p className="text-soft mt-2">{done ? 'Finished' : ex.rounds > 1 ? `Round ${round + 1} of ${ex.rounds}` : `Part ${at + 1} of ${ex.phases.length}`}</p>
                </div>
                <button type="button" onClick={stop} className="btn-line">{done ? 'All exercises' : 'End'}</button>
            </header>
            <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
                <div className="lg:col-span-8 border border-line rounded-2xl overflow-hidden">
                    <div className="h-1 bg-line"><div className="h-full bg-accent transition-all duration-1000 ease-linear" style={{ width: `${Math.min(100, (sec / total) * 100)}%` }} /></div>
                    {done ? (
                        <div className="min-h-[540px] flex flex-col items-center justify-center text-center p-6">
                            <Title as="h2">Well done</Title>
                            <p className="text-soft mt-2 mb-12">{ex.rounds > 1 ? `${ex.rounds} rounds` : 'The whole exercise'}, {lengthOf(ex)}.</p>
                            <div className="flex gap-4 flex-wrap justify-center">
                                <button type="button" onClick={() => navigate(homeForRole(role))} className="btn">{role === 'parent' ? 'Back to overview' : 'Back to dashboard'}</button>
                                <button type="button" onClick={() => start(ex)} className="btn-line">Once more</button>
                            </div>
                        </div>
                    ) : (
                        <div className="min-h-[540px] flex flex-col items-center justify-center p-6">
                            <MindVisual id={ex.id} phaseIndex={at} secondsLeft={Math.max(1, phase.duration - left)} currentPhase={phase} totalPhaseDuration={phase.duration} running={!paused} />
                            <p className={`text-center mt-6 max-w-[36rem] ${ex.voice ? 't-body min-h-[6em]' : 't-sub'}`} aria-live="polite">{phase.label}</p>
                            <div className="flex items-center gap-6 mt-6">
                                <button type="button" onClick={pause} className="btn min-w-[120px]">{paused ? 'Go on' : 'Pause'}</button>
                                <span className="text-soft tabular-nums">{clock(Math.max(0, total - sec))} left</span>
                            </div>
                        </div>
                    )}
                </div>
                <div className="lg:col-span-4 space-y-6">
                    <Panel title={ex.rounds > 1 ? 'Each round' : 'The parts'}>
                        <ol>
                            {ex.phases.map((p, i) => {
                                const now = !done && i === at;
                                return (
                                    <li key={i} aria-current={now ? 'step' : undefined} className={`flex items-center gap-4 border-b border-line last:border-0 py-2 transition-colors ${now ? 'font-semibold' : 'text-soft'}`}>
                                        <span className={`w-2 h-2 rounded-full shrink-0 transition-colors ${now ? 'bg-accent' : 'bg-line'}`} />
                                        {stepName(ex, i)}<span className="ml-auto tabular-nums">{p.duration} s</span>
                                    </li>
                                );
                            })}
                        </ol>
                    </Panel>
                    <Panel>{sound}</Panel>
                </div>
            </div>
        </Frame>
    );

    // ── Choosing one ─────────────────────────────────────────────────────────
    const shown = EXERCISES.filter((e) => moment === 'all' || e.moment === moment);
    const who = role === 'parent' ? (mine || '').split(' ')[0] : '';
    return (
        <Frame role={role}>
            {role === 'coach' && <button type="button" onClick={() => navigate(homeForRole(role))} className="min-h-[44px] t-label font-semibold text-soft hover:text-ink underline underline-offset-4">Dashboard</button>}
            <header className="mb-6">
                <Title>{role === 'parent' ? 'Calm and sleep' : 'Mental performance'}</Title>
                <p className="text-soft mt-2">{role === 'parent' ? `Short guided exercises to do with ${who || 'your child'} at home.` : 'Short guided exercises for your breathing and focus.'}</p>
            </header>

            <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 mb-12">
                <section className="lg:col-span-8 border border-line rounded-2xl p-4 sm:p-6 flex flex-col sm:flex-row sm:items-center gap-6">
                    <div className="flex-1 min-w-0">
                        <p className="text-soft t-label">{latest ? (who ? `Fits ${who}'s last check-in` : 'Fits your last check-in') : 'A good one to start with'}</p>
                        <h2 className="t-sub mt-1">{first.name}</h2>
                        <p className="mt-2 max-w-[32rem]">{first.description}</p>
                        {latest && (
                            <p className="text-soft t-label mt-2">
                                Sleep {latest.sleep}/10, energy {latest.energy}/10, soreness {latest.soreness}/10, mood {latest.mood}/10.
                            </p>
                        )}
                        <div className="flex flex-wrap items-center gap-x-6 gap-y-2 mt-6">
                            <button type="button" onClick={() => start(first)} className="btn">Start, {lengthOf(first)}</button>
                            <button type="button" onClick={() => start(second)} className="min-h-[44px] t-label font-semibold text-soft hover:text-ink underline underline-offset-4">Or {second.name}</button>
                        </div>
                    </div>
                    <div className="mind-orb self-center" aria-hidden="true"><i /><i /><i /></div>
                </section>
                <Panel title="Sound" className="lg:col-span-4">
                    {sound}
                    <p className="text-soft t-label mt-4">Body Scan and Visualisation are spoken, so you can close your eyes.</p>
                </Panel>
            </div>

            <div className="flex items-center justify-between gap-x-6 gap-y-4 mb-2 flex-wrap">
                <h2 className="t-sub">All exercises</h2>
                <Chips label="When" options={MOMENTS.map(([, label]) => label)} picked={[MOMENTS.find(([key]) => key === moment)[1]]} onToggle={(label) => setMoment(MOMENTS.find((m) => m[1] === label)[0])} />
            </div>
            <ul className="stagger" key={moment}>
                {shown.map((e) => (
                    <li key={e.id} className="border-b border-line">
                        <button type="button" onClick={() => start(e)} className="group w-full text-left grid md:grid-cols-12 gap-x-6 gap-y-4 md:items-center py-6">
                            <span className="md:col-span-6 xl:col-span-5">
                                <span className="block font-semibold">{e.name}</span>
                                <span className="block text-soft t-label mt-1">{e.description}</span>
                                <span className="block text-soft t-label">{e.when}</span>
                            </span>
                            <span className="md:col-span-4 xl:col-span-5"><Rhythm ex={e} /></span>
                            <span className="md:col-span-2 flex items-center justify-between md:justify-end gap-6 t-label">
                                <span className="text-soft whitespace-nowrap">{lengthOf(e)}</span>
                                <span className="flex items-center gap-2 font-semibold group-hover:text-soft">Start<Arrow /></span>
                            </span>
                        </button>
                    </li>
                ))}
            </ul>
        </Frame>
    );
}
