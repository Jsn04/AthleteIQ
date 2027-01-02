import React, { useState } from 'react';
import { METRICS } from '../../components/checkin/metrics';
import RatingStep from '../../components/checkin/RatingStep';
import LitWords from '../../components/motion/LitWords';
import Reveal from '../../components/motion/Reveal';
import { useInView } from '../../components/motion/useInView';
import Track from '../../components/squad/Track';
import SportIcon, { SPORTS } from './SportIcon';
import { SQUAD, story } from './squad';

const EASE = 'cubic-bezier(.2,.8,.2,1)';
const WRAP = 'max-w-[1360px] mx-auto px-4 sm:px-8';
const H2 = 'display text-5xl sm:text-6xl tracking-wide text-gray-100 leading-[.95]';

const Points = ({ items }) => (
    <ul className="mt-6 space-y-3">{items.map((t) => (
        <li key={t} className="flex gap-3 text-gray-300 leading-relaxed"><svg viewBox="0 0 20 20" width="20" height="20" className="shrink-0 mt-[3px] text-indigo-400" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="m4 10.5 4 4 8-9" /></svg>{t}</li>
    ))}</ul>
);

/** The real check-in. It can be answered here, and goes nowhere. */
function CheckIn() {
    const [step, setStep] = useState(0);
    const [given, setGiven] = useState({});
    const done = step === METRICS.length;
    const rate = (key, n) => {
        setGiven((g) => ({ ...g, [key]: n }));
        setTimeout(() => setStep((s) => (METRICS[s]?.key === key ? s + 1 : s)), 850);
    };
    return (
        <div className="mx-auto w-full max-w-[350px] rounded-[44px] border-[9px] border-[#05070d] bg-gray-900 outline outline-1 outline-white/15 px-5 pt-5 pb-7">
            <div className="mx-auto h-5 w-24 rounded-full bg-[#05070d] mb-5" aria-hidden="true" />
            <div className="flex gap-1.5 mb-6" aria-hidden="true">{METRICS.map((m, i) => <span key={m.key} className={`h-1 flex-1 rounded-full ${i < step ? 'bg-indigo-500' : i === step ? 'bg-indigo-300' : 'bg-gray-700'}`} />)}</div>
            <div className="min-h-[448px] flex flex-col justify-center">
                {done ? (
                    <div className="drop-in text-center px-2">
                        <p className="text-2xl font-bold text-white">That's the whole check-in</p>
                        <p className="text-gray-300 mt-3 leading-relaxed">Your coach would see it now. Nothing from here was saved.</p>
                        <button type="button" onClick={() => { setStep(0); setGiven({}); }} className="mt-6 rounded-xl border border-gray-600 hover:border-gray-300 px-5 py-2.5 font-semibold text-white transition-colors">Start again</button>
                    </div>
                ) : <RatingStep key={step} as="h3" metric={METRICS[step]} value={given[METRICS[step].key]} before={[]} onRate={rate} />}
            </div>
        </div>
    );
}

function SquadTrack() {
    const [at, setAt] = useState(0);
    const p = SQUAD.find((x) => x.athlete.id === at);
    return (
        <div>
            <Track people={SQUAD} picked={at} onPick={setAt} />
            <p className="mt-5 text-lg leading-relaxed text-gray-300 min-h-[3.6rem] max-w-[68ch]" aria-live="polite"><span className="font-bold text-white">{p.athlete.name}, {p.athlete.sport.toLowerCase()}.</span> {story(p)}</p>
        </div>
    );
}

const WEEK = [['Mon', 1], ['Tue', 1], ['Wed', 0], ['Thu', 1], ['Fri', 1], ['Sat', 1]];
/** The message a parent gets, with the week in it. */
function ParentMessage() {
    const [ref, seen] = useInView({ edge: 0.2 });
    return (
        <div ref={ref} className="max-w-[460px] w-full ml-auto">
            <div className="rounded-2xl rounded-tl-sm bg-[#123c33] p-2.5 text-[#e9f5f1]" style={{ opacity: seen ? 1 : 0, transform: seen ? 'none' : 'translateY(18px) scale(.97)', transformOrigin: '0 0', transition: `opacity .35s, transform .6s ${EASE}` }}>
                <div className="rounded-xl bg-[#f7f8fc] text-gray-900 p-5">
                    <p className="font-bold text-lg leading-tight">Meher's week</p>
                    <p className="text-sm text-gray-600">Trained 5 days out of 6</p>
                    <div className="flex justify-between mt-4">
                        {WEEK.map(([d, came], i) => (
                            <span key={d} className="text-center text-xs text-gray-600"><span className={`flex h-9 w-9 items-center justify-center rounded-full mb-1.5 ${came ? 'bg-emerald-600 text-white' : 'border border-dashed border-gray-400'}`} style={{ transform: seen ? 'none' : 'scale(0)', transition: `transform .45s ${EASE} ${300 + i * 80}ms` }}>
                                {came ? <svg viewBox="0 0 20 20" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2.6" strokeLinecap="round" strokeLinejoin="round"><path d="m4.5 10.5 3.7 3.7 7.3-8" /></svg> : null}</span>{d}</span>
                        ))}
                    </div>
                    <svg viewBox="0 0 400 92" className="w-full mt-4" role="img" aria-label="Energy went up through the week">
                        <path d="M6 70 82 62 158 66 234 44 310 36 394 20" pathLength="1" fill="none" stroke="#4f46e5" strokeWidth="4" strokeLinecap="round" strokeLinejoin="round" strokeDasharray="1" strokeDashoffset={seen ? 0 : 1} style={{ transition: `stroke-dashoffset 1.2s ${EASE} .5s` }} />
                        <path d="M0 90h400" stroke="#d1d5db" /><text x="6" y="44" fontSize="14" fill="#4b5563">Energy</text>
                    </svg>
                </div>
                <p className="px-2.5 pt-3 pb-1 leading-relaxed">Meher had a good week. Sleep was better than last week. For home: an early night before Saturday's meet.</p>
                <p className="text-right text-xs text-[#b5d5cb] px-2">6:42 pm</p>
            </div>
        </div>
    );
}

const WEEKS = [52, 58, 55, 61, 57, 60, 59, 86];
const Load = (seen) => (
    <div className="relative h-40 flex items-end gap-2 border-b border-white/15" role="img" aria-label="Eight weeks of training. This week is far above usual.">
        <span className="absolute inset-x-0 border-t border-dashed border-gray-500" style={{ bottom: '59%' }} /><span className="absolute left-0 text-sm text-gray-400" style={{ bottom: 'calc(59% + 5px)' }}>Usual</span>
        {WEEKS.map((n, i) => <span key={i} className="flex-1 rounded-t-sm origin-bottom" style={{ height: `${n}%`, background: i === 7 ? '#f59e0b' : '#4f46e5', transform: seen ? 'none' : 'scaleY(0)', transition: `transform .7s ${EASE} ${i * 60}ms` }} />)}
    </div>
);
const Results = (seen) => (
    <div className="relative h-40 border-b border-white/15" role="img" aria-label="200 metre time, from 27.4 to 25.9 seconds.">
        <svg viewBox="0 0 300 160" preserveAspectRatio="none" className="absolute inset-0 w-full h-full" aria-hidden="true"><path d="M4 126 62 116 120 104 178 108 236 66 292 36" pathLength="1" fill="none" stroke="#34d399" strokeWidth="3.5" vectorEffect="non-scaling-stroke" strokeLinecap="round" strokeLinejoin="round" strokeDasharray={seen ? 'none' : '0 1'} /></svg>
        <span className="absolute left-0 bottom-12 text-sm text-gray-400">27.4 s</span><span className="absolute right-0 top-0 text-sm font-bold text-emerald-300">25.9 s</span>
    </div>
);
const PLAN = [['Warm up', 10, '#3730a3'], ['Passing drills', 20, '#4f46e5'], ['Small games', 20, '#4338ca'], ['Stretch', 10, '#3730a3']];
const Plan = (seen) => (
    <div className="h-40 flex flex-col gap-1" role="img" aria-label="An hour: warm up 10 minutes, passing drills 20, small games 20, stretch 10.">
        {PLAN.map(([t, min, c], i) => <span key={t} className="flex items-center justify-between px-3.5 rounded-sm text-sm text-white origin-left" style={{ flex: `${min} 1 0`, background: c, transform: seen ? 'none' : 'scaleX(0)', transition: `transform .55s ${EASE} ${i * 110}ms` }}><span className="font-semibold">{t}</span>{min} min</span>)}
    </div>
);
function Small({ title, text, draw, index }) {
    const [ref, seen] = useInView({ edge: 0.15 });
    return <Reveal index={index}><div ref={ref}>{draw(seen)}<h3 className="display text-3xl tracking-wide text-gray-100 mt-6">{title}</h3><p className="text-gray-400 leading-relaxed mt-1.5">{text}</p></div></Reveal>;
}

const STEPS = [
    ['Create your academy', 'It takes two minutes. Add your sports and your squad.'],
    ['Athletes check in', 'Four questions on their own phone, before training.'],
    ['You see who needs a word', 'The whole squad sorted, with a reason next to every name.'],
];

export default function ProductStory({ onStart }) {
    return (
        <>
            <section className="max-w-5xl mx-auto px-6 py-24 sm:py-36">
                <LitWords className="display text-4xl sm:text-6xl leading-[1.04] tracking-wide text-center" text="Most coaches hear about an injury after it happens. AthleteIQ turns thirty second check-ins into early warnings, so the conversation starts first." />
            </section>

            <section id="features" className={`${WRAP} grid lg:grid-cols-2 gap-x-20 gap-y-12 items-center pb-28 sm:pb-40`}>
                <Reveal>
                    <h2 className={H2}>Four questions.<br />Thirty seconds.</h2>
                    <p className="text-gray-300 text-lg leading-relaxed mt-5 max-w-[46ch]">Energy, sleep, soreness and mood. Athletes answer before training from any phone browser, with no app to install. Try it here.</p>
                    <Points items={['Works for a squad of five or fifty', 'Athletes can add a note, like a sore knee or an exam week', 'Each one sees how they have felt over time']} />
                </Reveal>
                <Reveal index={1}><CheckIn /></Reveal>
            </section>

            <section className="border-y border-white/[0.07] bg-[#0b101c]">
                <div className={`${WRAP} py-20 sm:py-28`}>
                    <Reveal className="grid lg:grid-cols-2 gap-x-20 gap-y-5 items-end mb-10">
                        <h2 className={H2}>The whole squad,<br />from rest to ready.</h2>
                        <p className="text-gray-300 text-lg leading-relaxed max-w-[52ch]">Every athlete gets a score from 0 to 100, from today's answers and recent training. A triangle means injury risk. Tap a name to see why they stand where they do.</p>
                    </Reveal>
                    <Reveal index={1}><SquadTrack /></Reveal>
                </div>
            </section>

            <section className={`${WRAP} grid sm:grid-cols-2 lg:grid-cols-3 gap-x-14 gap-y-14 py-24 sm:py-36`}>
                <Small draw={Load} title="Training load" text="A sudden jump shows up as soon as it is logged, while there is still time to ease off." />
                <Small index={1} draw={Results} title="Results" text="Times, distances and weights over the season, next to how the athlete felt." />
                <Small index={2} draw={Plan} title="Session planner" text="A session drafted from how the squad feels today. Change anything before you use it." />
            </section>

            <section className={`${WRAP} grid lg:grid-cols-2 gap-x-20 gap-y-12 items-center pb-28 sm:pb-40`}>
                <Reveal>
                    <h2 className={H2}>Parents see<br />the week too.</h2>
                    <p className="text-gray-300 text-lg leading-relaxed mt-5 max-w-[46ch]">A short report each week says how training went and what would help at home. It goes out on WhatsApp, where parents already are.</p>
                    <Points items={['Attendance, energy and training on one page', 'Written in plain words, not scores', 'You choose when to send it']} />
                </Reveal>
                <ParentMessage />
            </section>

            <section id="how" className="border-y border-white/[0.07] bg-[#0b101c]">
                <div className={`${WRAP} py-20 sm:py-24`}>
                    <h2 className={`${H2} mb-12`}>Three steps. No hardware.</h2>
                    <ol className="grid md:grid-cols-3 gap-x-14 gap-y-10">
                        {STEPS.map(([t, text], i) => <li key={t}><Reveal index={i}><span className="display block text-7xl text-indigo-400 leading-none">{i + 1}</span><h3 className="text-xl font-bold text-gray-100 mt-4">{t}</h3><p className="text-gray-400 leading-relaxed mt-1.5 max-w-[38ch]">{text}</p></Reveal></li>)}
                    </ol>
                </div>
            </section>

            <section className={`${WRAP} py-24 sm:py-36`}>
                <div className="grid lg:grid-cols-[minmax(0,.8fr)_minmax(0,1.2fr)] gap-x-20 gap-y-12 items-center">
                    <Reveal>
                        <h2 className={H2}>One app.<br />Fifteen sports.</h2>
                        <p className="text-gray-300 text-lg leading-relaxed mt-5 max-w-[42ch]">A cricket club, a swimming squad and a gym all ask the same thing before a session: who is ready today?</p>
                        <button type="button" onClick={onStart} className="btn-indigo text-white font-bold px-8 py-4 rounded-xl mt-8">Create your academy</button>
                    </Reveal>
                    <ul className="grid grid-cols-3 sm:grid-cols-5 gap-y-9">
                        {SPORTS.map(([s], i) => <li key={s}><Reveal index={i % 5} className="flex flex-col items-center gap-3 text-center text-gray-300 hover:text-white transition-colors"><SportIcon sport={s} size={46} className="text-indigo-300" /><span className="text-sm">{s}</span></Reveal></li>)}
                    </ul>
                </div>
            </section>
        </>
    );
}
