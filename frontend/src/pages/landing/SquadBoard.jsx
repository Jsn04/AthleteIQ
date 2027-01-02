import React, { useEffect, useMemo, useState } from 'react';
import { METRICS } from '../../components/checkin/metrics';
import { LEVEL_FILL } from '../../components/common/risk';
import CountUp from '../../components/motion/CountUp';
import { prefersStill } from '../../components/motion/useInView';
import SportIcon from './SportIcon';
import SCENES, { DO, squadOf, story } from './squad';

const ROW = 50;
const SIZE = 6;
const ORDER = [3, 0, 4, 2, 5, 1]; // who answers first
const BEAT = 1150;
const REST = 5; // beats to read the finished list

/** Choosing a sport, for the whole page. */
function Sports({ at, onPick, playing }) {
    return (
        <div className="overflow-x-auto -mx-[var(--side)] px-[var(--side)] md:mx-0 md:px-0 [scrollbar-width:none]">
            <div className="relative flex w-max" role="group" aria-label="Show it for a sport">
                <span aria-hidden="true" className="absolute left-0 top-0 h-12 w-12 rounded-lg bg-indigo-600 overflow-hidden" style={{ transform: `translateX(${at * 56}px)`, transition: 'transform .5s cubic-bezier(.16,1,.3,1)' }}>
                    {playing && <span key={at} className="scene-time absolute bottom-0 left-0 h-[3px] w-full bg-white/80 origin-left" style={{ animationDuration: `${(SIZE + REST) * BEAT}ms` }} />}
                </span>
                {SCENES.map((s, i) => (
                    <button key={s.sport} type="button" title={s.sport} aria-label={s.sport} aria-pressed={at === i} onClick={() => onPick(i)}
                        className={`relative h-12 w-12 mr-2 flex items-center justify-center rounded-lg transition-colors ${at === i ? 'text-white' : 'text-gray-400 hover:text-white'}`}><SportIcon sport={s.sport} size={26} /></button>
                ))}
            </div>
        </div>
    );
}

/** The four answers behind a score. */
const Given = ({ row }) => (
    <ul className="space-y-2 text-sm">
        {METRICS.map((m) => <li key={m.key} className="grid grid-cols-[72px_minmax(0,1fr)_20px] items-center gap-4"><span>{m.label}</span><span className="h-1.5 rounded-full bg-white/10 overflow-hidden"><span className="block h-full rounded-full origin-left" style={{ background: m.track, transform: `scaleX(${row[m.key] / 10})`, transition: 'transform .6s cubic-bezier(.16,1,.3,1)' }} /></span><span className="text-right font-semibold text-white tabular-nums">{row[m.key]}</span></li>)}
    </ul>
);

/**
 * The minutes before training, played live: each athlete checks in and moves
 * to their place, the ones to look at first on top. Goes on to the next sport
 * by itself until somebody picks one, picks an athlete, or pauses it.
 */
export default function SquadBoard({ at, onSport }) {
    const [beat, setBeat] = useState(prefersStill() ? SIZE : 0);
    const [playing, setPlaying] = useState(!prefersStill());
    const [moving, setMoving] = useState(!prefersStill()); // on to the next sport by itself
    const [picked, setPicked] = useState(null);
    const box = React.useRef(null);
    const people = useMemo(() => squadOf(at, SIZE), [at]);

    useEffect(() => { setBeat(prefersStill() ? SIZE : 0); setPicked(null); }, [at]);
    useEffect(() => {
        if (!playing) return undefined;
        const t = setTimeout(() => {
            const r = box.current?.getBoundingClientRect();
            if (document.hidden || !r || r.bottom < 0 || r.top > window.innerHeight) { setBeat((b) => b + 0.0001); return; } // nobody is looking
            if (beat >= SIZE + REST) { if (moving) onSport((at + 1) % SCENES.length); else setPlaying(false); } else setBeat((b) => Math.floor(b) + 1);
        }, beat === 0 ? 900 : BEAT);
        return () => clearTimeout(t);
    }, [beat, playing, moving, at, onSport]);

    const n = Math.min(SIZE, Math.floor(beat));
    const isIn = (p) => ORDER.indexOf(p.athlete.id) < n;
    const sorted = [...people].sort((a, b) => (isIn(b) - isIn(a)) || (isIn(a) ? a.ready - b.ready : ORDER.indexOf(a.athlete.id) - ORDER.indexOf(b.athlete.id)));
    const newest = n > 0 && n < SIZE ? ORDER[n - 1] : null;
    const told = people.find((p) => p.athlete.id === picked) || (newest != null ? people[newest] : n ? sorted[0] : null);
    const choose = (i) => { setMoving(false); setPlaying(true); onSport(i); if (i === at) { setBeat(0); setPicked(null); } };

    return (
        <section ref={box} aria-label="An example squad checking in">
            <Sports at={at} onPick={choose} playing={playing && moving} />
            <div className="mt-4 rounded-xl ring-1 ring-white/10 bg-[#0d1322] overflow-hidden">
                <header className="flex items-center justify-between gap-4 pl-4 sm:pl-6 pr-4 h-[52px] border-b border-white/10">
                    <h2 className="font-bold text-gray-100 truncate">{SCENES[at].sport}, before training</h2>
                    <p className="flex items-center gap-4 text-sm text-gray-400 whitespace-nowrap"><span className="tabular-nums"><span className="font-semibold text-gray-100">{n} of {SIZE}</span> in</span>
                        <button type="button" onClick={() => { if (playing) { setPlaying(false); setBeat(SIZE); } else { setMoving(true); setPicked(null); if (beat >= SIZE) setBeat(0); setPlaying(true); } }} aria-label={playing ? 'Pause the example' : 'Play the example'} className="h-9 w-9 flex items-center justify-center rounded-lg text-gray-300 hover:text-white hover:bg-white/10 transition-colors">
                            <svg viewBox="0 0 16 16" width="15" height="15" fill="currentColor" aria-hidden="true">{playing ? <path d="M4 2.5h2.8v11H4zM9.2 2.5H12v11H9.2z" /> : <path d="M4 2.2v11.6L13.5 8z" />}</svg>
                        </button></p>
                </header>
                <div className="lg:grid lg:grid-cols-12 lg:gap-x-6">
                <ul className="relative lg:col-span-8 lg:-mr-6" style={{ height: SIZE * ROW }}>
                    {people.map((p) => {
                        const on = isIn(p);
                        const place = sorted.indexOf(p);
                        const lit = told === p;
                        return (
                            <li key={p.athlete.id} className="absolute inset-x-0 top-0" style={{ height: ROW, transform: `translateY(${place * ROW}px)`, zIndex: newest === p.athlete.id ? 2 : 1, transition: prefersStill() ? 'none' : 'transform .65s cubic-bezier(.16,1,.3,1)' }}>
                                <button type="button" aria-pressed={lit} disabled={!on} onClick={() => { setPicked(p.athlete.id); setPlaying(false); setBeat(SIZE); }}
                                    className={`w-full h-full grid grid-cols-[minmax(0,1fr)_34px_80px] sm:grid-cols-[170px_minmax(0,1fr)_34px_88px] items-center gap-x-4 px-4 sm:px-6 text-left border-b border-white/[0.06] transition-colors duration-500 ${lit ? 'bg-[#1b2440]' : 'bg-[#0d1322] enabled:hover:bg-[#131a2c]'}`}>
                                    <span className={`font-semibold truncate transition-colors duration-500 ${on ? 'text-gray-100' : 'text-gray-400'}`}>{p.athlete.name}</span>
                                    <span className="hidden sm:block h-2 rounded-sm bg-white/[0.07] overflow-hidden"><span className="block h-full w-full rounded-sm origin-left" style={{ background: LEVEL_FILL[p.plan], transform: `scaleX(${on ? p.ready / 100 : 0})`, transition: 'transform .9s cubic-bezier(.16,1,.3,1) .1s' }} /></span>
                                    <span className="text-right font-bold tabular-nums text-gray-100">{on && <CountUp value={p.ready} duration={700} />}</span>
                                    <span className={`text-sm ${on ? 'font-semibold' : 'text-gray-400'}`} style={on ? { color: p.plan === 'red' ? '#fb7185' : LEVEL_FILL[p.plan] } : undefined}>{on ? DO[p.plan] : 'Not yet'}</span>
                                </button>
                            </li>
                        );
                    })}
                </ul>
                <div className="lg:col-span-4 px-4 sm:px-6 py-4 min-h-[232px] leading-relaxed text-gray-300 bg-[#121a2d] flex flex-col justify-between gap-4">
                    {told ? <><p key={`${at}-${told.athlete.id}`} className="fade-in"><span className="block text-xl font-bold text-white mb-1">{told.athlete.name}</span>{story(told)}</p><Given row={told.row} /></> : <p>The squad is opening the check-in on their phones.</p>}
                </div>
                </div>
            </div>
        </section>
    );
}
