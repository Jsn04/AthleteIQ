import React, { useState } from 'react';
import Reveal from '../../components/motion/Reveal';
import useTween from '../../components/motion/useTween';
import SCENES from './squad';

const USUAL = 300; // minutes a week
const PAST = [290, 310, 295, 320, 300, 305, 298];
const say = (x) => (x > 1.5 ? ['#fb7185', 'Far more than usual. You would get a warning today.'] : x > 1.3 ? ['#fbbf24', 'A big jump. Spread it out, or plan a lighter day.'] : x < 0.8 ? ['#93c5fd', 'Lighter than usual. Right for a rest week.'] : ['#34d399', 'Close to usual. Carry on.']);
const time = (min) => `${Math.floor(min / 60)} h${min % 60 ? ` ${min % 60} min` : ''}`;
const Head = ({ title, text }) => <><h3 className="display text-4xl tracking-wide text-gray-100 leading-none">{title}</h3><p className="text-gray-400 leading-relaxed mt-2.5 mb-7 min-h-[3.3rem]">{text}</p></>;

/** Move this week's training and see when the page would speak up. */
function Load() {
    const [min, setMin] = useState(330);
    const [colour, words] = say(min / USUAL);
    return (
        <div>
            <Head title="Training load" text="Drag this week's training. You hear about a jump the moment it is logged." />
            <div className="relative h-44 flex items-end gap-2 border-b border-white/15" aria-hidden="true">
                <span className="absolute inset-x-0 border-t border-dashed border-gray-500" style={{ bottom: `${(USUAL / 560) * 100}%` }} /><span className="absolute left-0 text-sm text-gray-400" style={{ bottom: `calc(${(USUAL / 560) * 100}% + 5px)` }}>Usual</span>
                {[...PAST, min].map((n, i) => <span key={i} className="flex-1 rounded-t-sm" style={{ height: `${(n / 560) * 100}%`, background: i === 7 ? colour : '#3730a3', transition: 'height .25s cubic-bezier(.16,1,.3,1), background-color .3s' }} />)}
            </div>
            <input type="range" min="120" max="540" step="15" value={min} onChange={(e) => setMin(Number(e.target.value))} aria-label="Training this week" aria-valuetext={`${time(min)}. ${words}`} className="landing-range w-full mt-5" style={{ '--tone': colour }} />
            <p className="mt-3 leading-relaxed text-gray-300 min-h-[3.3rem]"><span className="font-bold text-white tabular-nums">{time(min)}.</span> {words}</p>
        </div>
    );
}

/** A season of one result. Move across it to read each week. */
function Results({ scene }) {
    const { name, unit, values, low } = scene.result;
    const [at, setAt] = useState(null);
    const top = Math.max(...values);
    const gap = top - Math.min(...values);
    const ys = useTween(values.map((v) => { const k = (v - Math.min(...values)) / gap; return Math.round((low ? 24 + k * 112 : 136 - k * 112) * 10) / 10; }), 800);
    const pts = ys.map((y, i) => [6 + i * 57.6, y]);
    const i = at ?? 5;
    const move = (e) => { const r = e.currentTarget.getBoundingClientRect(); setAt(Math.max(0, Math.min(5, Math.round(((e.clientX - r.left) / r.width) * 5)))); };
    return (
        <div>
            <Head title="Results" text={`${name} over six weeks, next to how the athlete felt.`} />
            <div className="relative h-44 border-b border-white/15 touch-pan-y cursor-crosshair" onPointerMove={move} onPointerDown={move} onPointerLeave={() => setAt(null)}>
                <svg viewBox="0 0 300 160" preserveAspectRatio="none" className="absolute inset-0 w-full h-full" role="img" aria-label={`${name}: ${values.join(', ')} ${unit}`}>
                    <path d={`M${pts.map((p) => p.join(' ')).join('L')}L294 160L6 160Z`} fill="#34d399" opacity=".1" />
                    <path d={`M${pts.map((p) => p.join(' ')).join('L')}`} fill="none" stroke="#34d399" strokeWidth="3.5" vectorEffect="non-scaling-stroke" strokeLinecap="round" strokeLinejoin="round" />
                </svg>
                <span className="absolute inset-y-0 w-px bg-white/25" style={{ left: `${(pts[i][0] / 300) * 100}%`, transition: 'left .2s cubic-bezier(.16,1,.3,1)' }} />
                <span className="absolute h-3.5 w-3.5 -ml-[7px] -mt-[7px] rounded-full bg-emerald-400 border-[3px] border-gray-950" style={{ left: `${(pts[i][0] / 300) * 100}%`, top: `${(pts[i][1] / 160) * 100}%`, transition: 'left .2s cubic-bezier(.16,1,.3,1), top .2s cubic-bezier(.16,1,.3,1)' }} />
            </div>
            <input type="range" min="0" max="5" value={i} onChange={(e) => setAt(Number(e.target.value))} aria-label="Week" aria-valuetext={`Week ${i + 1}: ${values[i]} ${unit}`} className="landing-range w-full mt-5" style={{ '--tone': '#34d399' }} />
            <p className="mt-3 leading-relaxed text-gray-300 min-h-[3.3rem]"><span className="font-bold text-white tabular-nums">{values[i]}{unit === '%' ? '%' : unit && ` ${unit}`}</span> in week {i + 1}{i > 0 && `. In week 1 it was ${values[0]}${unit === '%' ? '%' : ''}`}.</p>
        </div>
    );
}

/** The same hour, drafted for a fresh squad and for a tired one. */
function Plan({ scene }) {
    const [tired, setTired] = useState(false);
    const [a, b] = scene.drills;
    const parts = tired ? [['Long warm up', 15], [`${a}, easy pace`, 15], [`${b}, half the sets`, 15], ['Stretch and talk', 15]] : [['Warm up', 10], [a, 20], [b, 25], ['Stretch', 5]];
    const sizes = useTween(parts.map((p) => p[1]), 600);
    return (
        <div>
            <Head title="Session planner" text="A draft built from how the squad feels. Switch it and watch the hour change." />
            <div className="h-44 flex flex-col gap-1">
                {parts.map(([t, min], i) => <span key={i} className="flex items-center justify-between gap-3 px-3.5 rounded-sm text-sm text-white min-h-[24px]" style={{ flex: `${sizes[i]} 1 0`, background: tired ? ['#3b3f7a', '#4a4fa0', '#4a4fa0', '#3b3f7a'][i] : ['#3730a3', '#4f46e5', '#4f46e5', '#3730a3'][i], transition: 'background-color .5s' }}><span key={t} className="fade-in font-semibold truncate">{t}</span><span className="tabular-nums shrink-0">{min} min</span></span>)}
            </div>
            <div className="relative grid grid-cols-2 mt-5 rounded-lg bg-white/[0.07] p-1" role="group" aria-label="How the squad feels">
                <span aria-hidden="true" className="absolute inset-y-1 left-1 w-[calc(50%-4px)] rounded-md bg-indigo-600" style={{ transform: tired ? 'translateX(100%)' : 'none', transition: 'transform .4s cubic-bezier(.16,1,.3,1)' }} />
                {[['Squad is fresh', false], ['Squad is tired', true]].map(([t, v]) => <button key={t} type="button" aria-pressed={tired === v} onClick={() => setTired(v)} className={`relative py-2.5 rounded-md text-sm font-semibold transition-colors ${tired === v ? 'text-white' : 'text-gray-300 hover:text-white'}`}>{t}</button>)}
            </div>
        </div>
    );
}

export default function Tools({ at }) {
    const scene = SCENES[at];
    return (
        <section aria-label="Try the tools" className="border-y border-white/[0.07] bg-[#0b101c]">
            <div className="max-w-[1360px] mx-auto px-4 sm:px-8 py-20 sm:py-28 grid sm:grid-cols-2 lg:grid-cols-3 gap-x-16 gap-y-16">
                <Reveal><Load /></Reveal><Reveal index={1}><Results scene={scene} /></Reveal><Reveal index={2}><Plan scene={scene} /></Reveal>
            </div>
        </section>
    );
}
