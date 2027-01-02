import React from 'react';
import Reveal from '../../components/motion/Reveal';
import HoverLight from '../../components/motion/HoverLight';
import Tilt from '../../components/motion/Tilt';
import { useInView } from '../../components/motion/useInView';
import LineIcon from './LineIcon';

const EASE = 'cubic-bezier(.2,.8,.2,1)';
const SPORTS = ['Skating', 'Cricket', 'Football', 'Badminton', 'Basketball', 'Tennis', 'Swimming', 'Gymnastics', 'Athletics', 'Volleyball', 'Kabaddi', 'Wrestling', 'Boxing', 'Cycling', 'Gym and fitness'];

/** One thing the site does, shown as its graph. */
function Tile({ title, note, className = '', index = 0, children }) {
    const [ref, seen] = useInView({ edge: 0.15 });
    return (
        <Reveal index={index} className={className}>
            <HoverLight className="h-full rounded-3xl border border-white/[0.07] bg-gray-900/70 p-6 sm:p-8">
                <div ref={ref} className="h-full flex flex-col">
                    <h3 className="display text-3xl tracking-wide text-gray-100 leading-none">{title}</h3>
                    <p className="text-gray-400 mt-2 mb-7">{note}</p>
                    <div className="mt-auto">{children(seen)}</div>
                </div>
            </HoverLight>
        </Reveal>
    );
}

const WEEKS = [52, 58, 55, 61, 57, 60, 59, 84];
const Load = (seen) => (
    <div role="img" aria-label="Training load over eight weeks. This week is well above usual.">
        <div className="relative h-44 flex items-end gap-2 sm:gap-3">
            <span className="absolute inset-x-0 border-t border-dashed border-gray-500" style={{ bottom: '58%' }} />
            <span className="absolute left-0 text-sm text-gray-400" style={{ bottom: 'calc(58% + 6px)' }}>Usual</span>
            {WEEKS.map((n, i) => (
                <span key={i} className="relative flex-1 rounded-t-lg origin-bottom" style={{ height: `${n}%`, background: i === 7 ? '#f59e0b' : '#6366f1', opacity: i === 7 ? 1 : 0.75, transform: seen ? 'none' : 'scaleY(0)', transition: `transform .8s ${EASE} ${i * 70}ms` }} />
            ))}
        </div>
        <p className="flex justify-between text-sm text-gray-400 mt-3 pt-3 border-t border-white/10"><span>8 weeks ago</span><span className="text-amber-300 font-semibold">This week</span></p>
    </div>
);

const TIMES = [57.3, 56.9, 56.4, 56.5, 55.1, 54.1];
const PTS = TIMES.map((t, i) => [6 + i * 57.6, 132 - (57.8 - t) * 31]);
const LINE = PTS.map(([x, y], i) => `${i ? 'L' : 'M'}${x} ${y}`).join(' ');
const Results = (seen) => (
    <div role="img" aria-label="500 metre time, from 57.3 to 54.1 seconds over six weeks.">
        <svg viewBox="0 0 300 146" className="w-full overflow-visible" aria-hidden="true">
            <defs><linearGradient id="resultFill" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor="#10b981" stopOpacity=".35" /><stop offset="1" stopColor="#10b981" stopOpacity="0" /></linearGradient></defs>
            <path d={`${LINE} L294 146 L6 146 Z`} fill="url(#resultFill)" style={{ opacity: seen ? 1 : 0, transition: 'opacity .9s ease .7s' }} />
            <path d={LINE} pathLength="1" fill="none" stroke="#34d399" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" strokeDasharray="1" strokeDashoffset={seen ? 0 : 1} style={{ transition: `stroke-dashoffset 1.4s ${EASE} .1s` }} />
            <circle cx={PTS[5][0]} cy={PTS[5][1]} r="6" fill="#34d399" stroke="#111827" strokeWidth="3" style={{ opacity: seen ? 1 : 0, transition: 'opacity .3s ease 1.2s' }} />
        </svg>
        <p className="flex justify-between text-sm text-gray-400 mt-3 pt-3 border-t border-white/10"><span>57.3 s</span><span className="text-emerald-300 font-semibold">54.1 s</span></p>
    </div>
);

const DAYS = [['M', 1], ['T', 1], ['W', 0], ['T', 1], ['F', 1], ['S', 1]];
const Week = (seen) => (
    <div role="img" aria-label="Trained five days out of six this week.">
        <div className="flex justify-between">
            {DAYS.map(([d, came], i) => (
                <span key={i} className="text-center text-sm text-gray-400">
                    <span className={`flex w-9 h-9 sm:w-10 sm:h-10 items-center justify-center rounded-full mb-2 ${came ? 'bg-emerald-500/20 text-emerald-300' : 'bg-gray-800 text-gray-400'}`}
                        style={{ transform: seen ? 'none' : 'scale(0)', transition: `transform .5s ${EASE} ${i * 80}ms` }}>{came ? '✓' : '–'}</span>{d}
                </span>
            ))}
        </div>
    </div>
);

const PLAN = [['Warm up', 10, '#4338ca'], ['Drills', 20, '#4f46e5'], ['Laps', 20, '#5850e6'], ['Stretch', 10, '#4338ca']];
const Plan = (seen) => (
    <div className="flex gap-1.5 h-24" role="img" aria-label="A one hour session: warm up 10 minutes, drills 20, laps 20, stretch 10.">
        {PLAN.map(([t, min, colour], i) => (
            <span key={t} className="rounded-xl px-2 sm:px-4 py-3 flex flex-col justify-between origin-left overflow-hidden" style={{ flex: `${min} 1 0`, minWidth: 66, background: colour, transform: seen ? 'none' : 'scaleX(0)', opacity: seen ? 1 : 0, transition: `transform .6s ${EASE} ${i * 130}ms, opacity .3s ease ${i * 130}ms` }}>
                <span className="text-white text-xs sm:text-sm font-semibold whitespace-nowrap">{t}</span>
                <span className="text-white text-xs sm:text-sm whitespace-nowrap">{min} min</span>
            </span>
        ))}
    </div>
);

const STEPS = [['planner', 'Add your squad'], ['checkin', 'They check in'], ['score', 'See who is ready']];

export default function ProductStory({ onStart }) {
    const wrap = 'max-w-[1360px] mx-auto px-4 sm:px-8';
    return (
        <>
            <section id="features" className={`${wrap} pt-20 sm:pt-28`}>
                <div className="grid lg:grid-cols-12 gap-4 sm:gap-5">
                    <Tile className="lg:col-span-7" title="Training load" note="Spot a sudden jump.">{Load}</Tile>
                    <Tile className="lg:col-span-5" index={1} title="Results" note="500 m time over six weeks.">{Results}</Tile>
                    <Tile className="lg:col-span-5" title="Parent report" note="Their week, sent on WhatsApp.">{Week}</Tile>
                    <Tile className="lg:col-span-7" index={1} title="Session planner" note="Built around how the squad feels today.">{Plan}</Tile>
                </div>
            </section>

            <section id="how" className={`${wrap} pt-20 sm:pt-28`}>
                <ol className="grid sm:grid-cols-3 gap-8 sm:gap-5">
                    {STEPS.map(([icon, title], i) => (
                        <li key={title}>
                            <Reveal index={i} className="flex items-center gap-4">
                                <span className="flex h-14 w-14 shrink-0 items-center justify-center rounded-2xl bg-indigo-500/15 text-indigo-300"><LineIcon name={icon} size={26} /></span>
                                <span className="display text-3xl tracking-wide text-gray-100 leading-none"><span className="text-indigo-300 mr-2">{i + 1}</span>{title}</span>
                            </Reveal>
                        </li>
                    ))}
                </ol>
            </section>

            <section className={`${wrap} pt-20 sm:pt-28 pb-24 sm:pb-32`}>
                <div className="flex flex-wrap gap-2.5 sm:gap-3">
                    {SPORTS.map((s, i) => (
                        <Reveal key={s} index={i % 6}>
                            <Tilt max={10} className="rounded-full border border-white/[0.08] bg-white/[0.03] px-5 py-2.5 text-sm font-semibold text-gray-300 hover:border-indigo-500/40 hover:text-white">{s}</Tilt>
                        </Reveal>
                    ))}
                </div>
                <button type="button" onClick={onStart} className="btn-indigo text-white font-bold px-8 py-4 rounded-xl mt-10">Create your academy</button>
            </section>
        </>
    );
}
