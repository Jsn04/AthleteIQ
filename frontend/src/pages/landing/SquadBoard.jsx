import React, { useState } from 'react';
import { LEVEL_FILL, readyLevel } from '../../components/common/risk';

// A made-up squad: name, ready to train, then energy, sleep, soreness and mood.
const SQUAD = [
    ['Aarav', 41, [3, 3, 8, 5]], ['Ira', 55, [5, 4, 7, 6]], ['Tara', 88, [9, 8, 2, 9]], ['Rohan', 74, [7, 7, 4, 8]],
    ['Meher', 82, [8, 8, 3, 8]], ['Kabir', 57, [6, 4, 5, 4]], ['Vihaan', 76, [7, 8, 4, 7]], ['Sara', 85, [8, 9, 2, 8]],
    ['Yash', 71, [7, 6, 4, 7]], ['Anaya', 80, [8, 7, 3, 8]], ['Diya', 69, [7, 6, 5, 7]], ['Neel', 72, [7, 7, 4, 7]],
];
const FEEL = [['Energy', '#60a5fa'], ['Sleep', '#a78bfa'], ['Soreness', '#fb7185'], ['Mood', '#fbbf24']];
const PLAN = { green: 'Train', yellow: 'Go easier', red: 'Rest' };
const mean = (k) => SQUAD.reduce((sum, a) => sum + a[2][k], 0) / SQUAD.length;
const RING = 2 * Math.PI * 42;

/** The squad at a glance. Point at or tap a bar to see how that athlete answered. */
export default function SquadBoard() {
    const [hover, setHover] = useState(null);
    const [kept, setKept] = useState(null);
    const at = hover ?? kept;
    const one = at == null ? null : SQUAD[at];
    const score = one ? one[1] : Math.round(SQUAD.reduce((sum, a) => sum + a[1], 0) / SQUAD.length);
    const level = readyLevel(score);
    return (
        <div className="rounded-3xl border border-white/[0.07] bg-gray-900/70 p-5 sm:p-7">
            <div className="flex items-baseline justify-between gap-4">
                <h2 className="font-bold text-gray-100">Ready to train today</h2>
                <p className="text-gray-400 text-sm">Example squad. Tap a bar.</p>
            </div>

            <div className="flex items-end gap-1.5 sm:gap-2.5 h-40 sm:h-44 mt-5" role="group" aria-label="Ready to train score for each athlete" onPointerLeave={() => setHover(null)}>
                {SQUAD.map(([name, n], i) => (
                    <button key={name} type="button" aria-label={`${name}, ${n} out of 100, ${PLAN[readyLevel(n)]}`} aria-pressed={kept === i}
                        onPointerEnter={(e) => e.pointerType === 'mouse' && setHover(i)} onClick={() => setKept(kept === i ? null : i)}
                        className="relative flex-1 h-full flex items-end rounded-lg hover:bg-white/[0.04] transition-colors">
                        {at === i && <span className="absolute inset-x-0 text-center text-sm font-bold text-white" style={{ bottom: `calc(${n * 0.86}% + 4px)` }}>{n}</span>}
                        <span className="bar-rise block w-full rounded-t-md sm:rounded-t-lg transition-opacity duration-200" style={{ height: `${n * 0.86}%`, background: LEVEL_FILL[readyLevel(n)], opacity: at == null || at === i ? 0.92 : 0.28, animationDelay: `${180 + i * 55}ms` }} />
                    </button>
                ))}
            </div>
            <div className="h-px bg-white/10" />
            <div className="flex flex-wrap gap-x-5 gap-y-1 mt-3 text-sm text-gray-400">
                {Object.entries(PLAN).map(([k, t]) => <span key={k} className="flex items-center gap-2"><span className="w-2.5 h-2.5 rounded-full" style={{ background: LEVEL_FILL[k] }} />{t}</span>)}
            </div>

            <div className="grid grid-cols-[auto_1fr] gap-6 sm:gap-9 items-center mt-6 pt-6 border-t border-white/[0.07]">
                <div className="text-center">
                    <div className="relative w-28 h-28">
                        <svg viewBox="0 0 100 100" className="w-full h-full -rotate-90" aria-hidden="true">
                            <circle cx="50" cy="50" r="42" fill="none" stroke="#1f2937" strokeWidth="8" />
                            <circle cx="50" cy="50" r="42" fill="none" stroke={LEVEL_FILL[level]} strokeWidth="8" strokeLinecap="round" strokeDasharray={RING} strokeDashoffset={RING * (1 - score / 100)} style={{ transition: 'stroke-dashoffset .5s cubic-bezier(.2,.8,.2,1), stroke .3s' }} />
                        </svg>
                        <span className="absolute inset-0 flex items-center justify-center text-3xl font-bold text-gray-100">{score}</span>
                    </div>
                    <p className="text-sm font-semibold text-gray-200 mt-2" aria-live="polite">{one ? one[0] : 'Whole squad'}</p>
                </div>
                <div className="space-y-3.5">
                    {FEEL.map(([label, colour], k) => {
                        const n = one ? one[2][k] : mean(k);
                        return (
                            <div key={label} className="grid grid-cols-[68px_1fr_28px] items-center gap-3 text-sm">
                                <span className="text-gray-400">{label}</span>
                                <span className="h-2.5 rounded-full bg-gray-800 overflow-hidden"><span className="block h-full rounded-full" style={{ width: `${n * 10}%`, background: colour, transition: 'width .5s cubic-bezier(.2,.8,.2,1)' }} /></span>
                                <span className="text-right font-semibold text-gray-200">{Math.round(n)}</span>
                            </div>
                        );
                    })}
                </div>
            </div>
        </div>
    );
}
