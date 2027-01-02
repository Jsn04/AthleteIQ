import React, { useRef, useState } from 'react';
import { METRICS, wordFor } from '../../components/checkin/metrics';
import { LEVEL_FILL, LEVEL_TEXT, readyLevel } from '../../components/common/risk';
import { useInView } from '../../components/motion/useInView';
import useTween from '../../components/motion/useTween';

const EASE = 'cubic-bezier(.16,1,.3,1)';
const SMALL = 'text-sm text-gray-300 leading-relaxed';

/** The four questions, one tap each, with the time the visitor took. */
function CheckIn() {
    const [given, setGiven] = useState([]);
    const began = useRef(0);
    const [took, setTook] = useState(0);
    const m = METRICS[given.length];
    const tap = (n) => {
        if (!given.length) began.current = performance.now();
        if (given.length === 3) setTook(Math.max(1, Math.round((performance.now() - began.current) / 1000)));
        setGiven([...given, n]);
    };
    if (!m) {
        return (
            <div className="h-full flex flex-col justify-between fade-in">
                <ul className="grid grid-cols-2 gap-x-6 gap-y-3">{METRICS.map((x, i) => <li key={x.key} className={SMALL}><span className="font-semibold text-white">{x.label} {given[i]}</span><span className="block text-gray-400">{wordFor(x, given[i])}</span></li>)}</ul>
                <p className={SMALL}><span className="font-semibold text-white">Done in {took} {took === 1 ? 'second' : 'seconds'}.</span> <button type="button" onClick={() => setGiven([])} className="text-indigo-300 hover:text-white underline underline-offset-4">Answer again</button></p>
            </div>
        );
    }
    return (
        <div className="h-full flex flex-col justify-between">
            <p key={m.key} className="fade-in font-semibold text-white">{m.ask}</p>
            <div>
                <div className="flex items-end gap-1.5 h-24" role="group" aria-label={m.ask}>
                    {Array.from({ length: 10 }, (_, i) => (
                        <button key={i} type="button" aria-label={`${i + 1} out of 10`} onClick={() => tap(i + 1)} className="group flex-1 h-full flex items-end">
                            <span className="w-full rounded-t-[3px] opacity-55 group-hover:opacity-100 transition-opacity" style={{ height: `${24 + i * 8.4}%`, background: m.track, transition: 'background-color .5s, opacity .15s' }} />
                        </button>
                    ))}
                </div>
                <div className="flex justify-between text-sm text-gray-400 mt-2"><span>{m.low}</span><span>{m.high}</span></div>
            </div>
        </div>
    );
}

const WEEK = [['Mon', 78, 'Slept well and feels fresh.'], ['Tue', 71, 'A little sore after Monday.'], ['Wed', 56, 'Short sleep and sore legs.'], ['Thu', 43, 'Slept badly and very sore.'], ['Fri', 62, 'Better after a rest day.'], ['Sat', 84, 'Two good nights of sleep.']];
/** A week of scores, each with its reason. */
function Score({ live }) {
    const [day, setDay] = useState(3);
    const [name, score, why] = WEEK[day];
    return (
        <div className="h-full flex flex-col justify-between">
            <p className={`${SMALL} min-h-[2.9rem]`} aria-live="polite"><span className={`font-bold ${LEVEL_TEXT[readyLevel(score)]}`}>{name}, {score}.</span> {why}</p>
            <div className="flex items-end gap-2 h-[120px]" role="group" aria-label="Scores through a week">
                {WEEK.map(([d, n], i) => (
                    <button key={d} type="button" aria-pressed={day === i} aria-label={`${d}, ${n}`} onClick={() => setDay(i)} onPointerEnter={() => setDay(i)} className="flex-1 h-full flex flex-col justify-end gap-2 text-sm">
                        <span className="w-full rounded-t-[3px] origin-bottom" style={{ height: `${n}%`, background: LEVEL_FILL[readyLevel(n)], opacity: day === i ? 1 : 0.38, transform: `scaleY(${live ? 1 : 0})`, transition: `transform .8s ${EASE} ${i * 70}ms, opacity .2s` }} />
                        <span className={day === i ? 'text-white font-semibold' : 'text-gray-400'}>{d}</span>
                    </button>
                ))}
            </div>
        </div>
    );
}

const USUAL = 300; // minutes a week
const PAST = [290, 310, 295, 320, 300, 305, 298];
const say = (x) => (x > 1.5 ? ['#f43f5e', 'Far above usual. You get a warning.'] : x > 1.3 ? ['#f59e0b', 'A big jump. Plan a lighter day.'] : x < 0.8 ? ['#60a5fa', 'Lighter than usual.'] : ['#10b981', 'Close to usual.']);
const time = (min) => `${Math.floor(min / 60)} h${min % 60 ? ` ${min % 60} min` : ''}`;
/** Move this week's training and see when the page would speak up. */
function Load() {
    const [min, setMin] = useState(420);
    const [colour, words] = say(min / USUAL);
    const line = `${(USUAL / 560) * 100}%`;
    return (
        <div className="h-full flex flex-col justify-between">
            <p className={SMALL}><span className="font-bold text-white tabular-nums">{time(min)}.</span> {words}</p>
            <div>
                <div className="relative h-[104px] flex items-end gap-2" aria-hidden="true">
                    <span className="absolute inset-x-0 border-t border-dashed border-gray-400/70 z-10" style={{ bottom: line }} />
                    {[...PAST, min].map((n, i) => <span key={i} className="flex-1 rounded-t-[3px]" style={{ height: `${(n / 560) * 100}%`, background: i === 7 ? colour : '#3730a3', transition: `height .25s ${EASE}, background-color .3s` }} />)}
                </div>
                <input type="range" min="120" max="540" step="15" value={min} onChange={(e) => setMin(Number(e.target.value))} aria-label="Training this week" aria-valuetext={`${time(min)}. ${words}`} className="landing-range w-full mt-2 block" style={{ '--tone': colour }} />
            </div>
        </div>
    );
}

const SIGNS = [['Sore knee', 32], ['Short sleep', 15], ['Big jump in training', 27]];
const LANE = [['Low', 40, 'green'], ['Careful', 30, 'yellow'], ['High', 30, 'red']];
/** What pushes the risk of an injury up. */
function Risk() {
    const [on, setOn] = useState([true, false, false]);
    const sum = 12 + SIGNS.reduce((n, s, i) => n + (on[i] ? s[1] : 0), 0);
    const level = sum >= 70 ? 2 : sum >= 40 ? 1 : 0;
    return (
        <div className="h-full flex flex-col justify-between">
            <div>
                <div className="relative pt-4" role="img" aria-label={`Injury risk: ${LANE[level][0]}`}>
                    <span className="absolute top-0 -ml-[7px] border-x-[7px] border-x-transparent border-t-[9px] border-t-white" style={{ left: `${sum}%`, transition: `left .6s ${EASE}` }} />
                    <div className="flex gap-1">{LANE.map(([t, w, c], i) => <span key={t} style={{ width: `${w}%` }}><span className="block h-3 rounded-sm transition-opacity duration-300" style={{ background: LEVEL_FILL[c], opacity: level === i ? 1 : 0.28 }} /><span className={`block text-sm mt-2 ${level === i ? 'text-white font-semibold' : 'text-gray-400'}`}>{t}</span></span>)}</div>
                </div>
            </div>
            <div className="space-y-1.5" role="group" aria-label="What happened this week">
                {SIGNS.map(([t], i) => (
                    <button key={t} type="button" role="switch" aria-checked={on[i]} onClick={() => setOn(on.map((v, k) => (k === i ? !v : v)))} className="w-full flex items-center justify-between text-sm text-gray-200 hover:text-white py-0.5">
                        {t}<span className={`relative h-5 w-9 rounded-full transition-colors ${on[i] ? 'bg-indigo-500' : 'bg-gray-700'}`}><span className="absolute top-0.5 left-0.5 h-4 w-4 rounded-full bg-white" style={{ transform: on[i] ? 'translateX(16px)' : 'none', transition: `transform .3s ${EASE}` }} /></span>
                    </button>
                ))}
            </div>
        </div>
    );
}

/** The message a parent gets. */
function Parent({ live }) {
    return (
        <div className="h-full flex items-center">
            <div className="w-full rounded-xl rounded-tl-none bg-[#123c33] text-[#e9f5f1] p-4 text-sm leading-relaxed" style={{ opacity: live ? 1 : 0, transform: live ? 'none' : 'translateY(18px) scale(.97)', transformOrigin: '0 0', transition: `opacity .4s .25s, transform .7s ${EASE} .25s` }}>
                <p className="font-semibold text-white">Meher's week</p>
                <div className="flex gap-1.5 my-2.5" role="img" aria-label="Trained 5 days out of 6">{[1, 1, 0, 1, 1, 1].map((c, i) => <span key={i} className={`h-2 flex-1 rounded-full ${c ? 'bg-emerald-400' : 'bg-white/15'}`} style={{ transform: `scaleX(${live ? 1 : 0})`, transformOrigin: 'left', transition: `transform .4s ${EASE} ${600 + i * 90}ms` }} />)}</div>
                <p>Trained 5 days out of 6 and slept better than last week. For home: an early night before Saturday.</p>
                <p className="text-right text-[#b5d5cb] mt-1">6:42 pm</p>
            </div>
        </div>
    );
}

/** The same hour, drafted for a fresh squad and for a tired one. */
function Plan({ drills: [a, b] }) {
    const [tired, setTired] = useState(false);
    const parts = tired ? [['Long warm up', 15], [`${a}, easy`, 15], [`${b}, half`, 15], ['Stretch', 15]] : [['Warm up', 10], [a, 20], [b, 20], ['Stretch', 10]];
    const sizes = useTween(parts.map((p) => p[1]), 600);
    return (
        <div className="h-full flex flex-col justify-between gap-3">
            <div className="flex-1 flex flex-col gap-1">
                {parts.map(([t, min], i) => <span key={i} className="flex items-center justify-between gap-3 px-3 rounded-[3px] text-sm text-white min-h-[22px]" style={{ flex: `${sizes[i]} 1 0`, background: i % 3 ? (tired ? '#4a4fa0' : '#4f46e5') : (tired ? '#333869' : '#3730a3'), transition: 'background-color .5s' }}><span key={t} className="fade-in font-semibold truncate">{t}</span><span className="tabular-nums shrink-0">{min} min</span></span>)}
            </div>
            <div className="relative grid grid-cols-2 rounded-lg bg-white/[0.07] p-1" role="group" aria-label="How the squad feels">
                <span aria-hidden="true" className="absolute inset-y-1 left-1 w-[calc(50%-4px)] rounded-md bg-indigo-600" style={{ transform: tired ? 'translateX(100%)' : 'none', transition: `transform .4s ${EASE}` }} />
                {[['Squad is fresh', false], ['Squad is tired', true]].map(([t, v]) => <button key={t} type="button" aria-pressed={tired === v} onClick={() => setTired(v)} className={`relative py-1.5 rounded-md text-sm font-semibold transition-colors ${tired === v ? 'text-white' : 'text-gray-300 hover:text-white'}`}>{t}</button>)}
            </div>
        </div>
    );
}

const FEATURES = [
    [CheckIn, '30-second check-in', 'Four questions on any phone browser, before training. Try it.'],
    [Score, 'One ready to train score', 'From 0 to 100 for every athlete, every day, with the reason.'],
    [Load, 'Training load', 'A sudden jump shows up before it hurts. Drag this week.'],
    [Risk, 'Injury risk', 'Answers, training and old injuries together. Switch one on.'],
    [Parent, 'Parent reports', 'The week in one WhatsApp message. You choose when to send it.'],
    [Plan, 'Session planner', 'A draft from how the squad feels, yours to change.'],
];

/** The six things a coach gets, each one working. One sheet, not six cards. */
export default function Features({ drills }) {
    const [ref, seen] = useInView({ edge: 0.15 });
    return (
        <div ref={ref} className="grid md:grid-cols-2 lg:grid-cols-3 gap-px rounded-2xl overflow-hidden border border-white/10 bg-white/10">
            {FEATURES.map(([Part, title, text]) => (
                <section key={title} aria-label={title} className="bg-[#0a0f1c] p-6 sm:p-8">
                    <div className="h-[184px]"><Part live={seen} drills={drills} /></div>
                    <h3 className="display text-[2rem] tracking-wide text-white leading-none mt-8">{title}</h3>
                    <p className="text-gray-400 leading-relaxed mt-2">{text}</p>
                </section>
            ))}
        </div>
    );
}
