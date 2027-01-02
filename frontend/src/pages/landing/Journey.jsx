import React, { useEffect, useRef, useState } from 'react';
import { METRICS } from '../../components/checkin/metrics';
import { useInView } from '../../components/motion/useInView';
import Track from '../../components/squad/Track';
import CheckInPhone from './CheckInPhone';
import { SQUAD, story, visitor } from './squad';

const EASE = 'cubic-bezier(.16,1,.3,1)';
const STEPS = [
    ['Athletes', 'Four questions. Thirty seconds.', 'Energy, sleep, soreness and mood, from any phone browser. No app to install. Go on, answer them yourself.'],
    ['Coaches', 'The whole squad, from rest to ready.', 'Every answer becomes a score from 0 to 100, next to recent training. Tap a name to see why they stand where they do.'],
    ['Parents', 'Parents see the week too.', 'One short report on WhatsApp: how training went, and what would help at home. You choose when to send it.'],
];
const WEEK = [['Mon', 1], ['Tue', 1], ['Wed', 0], ['Thu', 1], ['Fri', 1], ['Sat', 1]];

function CoachStage({ you, live }) {
    const [at, setAt] = useState(0);
    useEffect(() => { if (you) setAt('you'); }, [you]);
    const people = you && live ? [...SQUAD, you] : SQUAD;
    const p = people.find((x) => x.athlete.id === at) || people[0];
    return (
        <div className="rounded-xl border border-white/10 bg-[#0d1322] p-4 sm:p-5">
            <Track people={people} picked={p.athlete.id} onPick={setAt} wideFrom={620} />
            <p className="mt-5 px-1 leading-relaxed text-gray-300 min-h-[5rem]" aria-live="polite"><span className="font-bold text-white">{p.athlete.id === 'you' ? `You, ${p.ready} out of 100.` : `${p.athlete.name}.`}</span> {story(p)}{!you && ' Answer the four questions above and you stand here too.'}</p>
        </div>
    );
}

/** The message a parent gets, with the week in it. */
function ParentStage({ you, live }) {
    const name = you ? 'Your' : "Meher's";
    const last = you ? you.row.energy : 8;
    const line = [5, 6, 5, 7, 7, last].map((v, i) => `${i ? 'L' : 'M'}${8 + i * 77} ${92 - v * 8}`).join(' ');
    return (
        <div className="max-w-[460px] w-full mx-auto rounded-2xl rounded-tl-sm bg-[#123c33] p-2.5 text-[#e9f5f1]">
            <div className="rounded-xl bg-[#f7f8fc] text-gray-900 p-5">
                <p className="font-bold text-lg leading-tight">{name} week</p>
                <p className="text-sm text-gray-600">Trained 5 days out of 6</p>
                <div className="flex justify-between mt-4">
                    {WEEK.map(([d, came], i) => (
                        <span key={d} className="text-center text-xs text-gray-600"><span className={`flex h-9 w-9 items-center justify-center rounded-full mb-1.5 ${came ? 'bg-emerald-600 text-white' : 'border border-dashed border-gray-400'}`} style={{ transform: live ? 'none' : 'scale(0)', transition: `transform .45s ${EASE} ${live ? 250 + i * 80 : 0}ms` }}>
                            {came ? <svg viewBox="0 0 20 20" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2.6" strokeLinecap="round" strokeLinejoin="round"><path d="m4.5 10.5 3.7 3.7 7.3-8" /></svg> : null}</span>{d}</span>
                    ))}
                </div>
                <p className="text-sm text-gray-600 mt-5">Energy</p>
                <svg viewBox="0 0 400 96" className="w-full" role="img" aria-label="Energy through the week">
                    <path d={line} pathLength="1" fill="none" stroke="#4f46e5" strokeWidth="4" strokeLinecap="round" strokeLinejoin="round" strokeDasharray="1 1" strokeDashoffset={live ? 0 : 1} style={{ transition: `stroke-dashoffset 1.1s ${EASE} .45s` }} />
                    <circle cx="393" cy={92 - last * 8} r="6" fill="#4f46e5" style={{ opacity: live ? 1 : 0, transition: 'opacity .3s 1.2s' }} />
                </svg>
            </div>
            <p className="px-2.5 pt-3 pb-1 leading-relaxed" style={{ opacity: live ? 1 : 0, transition: 'opacity .5s .7s' }}>{you
                ? (you.row.sleep <= 5 ? 'A good week, but sleep was short last night. For home: lights out half an hour earlier.' : 'A good week, and a good night of sleep before today. For home: keep the same bedtime.')
                : 'Meher had a good week. Sleep was better than last week. For home: an early night before Saturday.'}</p>
            <p className="text-right text-xs text-[#b5d5cb] px-2">6:42 pm</p>
        </div>
    );
}

const Words = ({ i }) => (<><h2 className="display text-5xl xl:text-7xl tracking-wide text-gray-100 leading-[.94]">{STEPS[i][1]}</h2><p className="text-gray-300 text-lg leading-relaxed mt-5 max-w-[40ch]">{STEPS[i][2]}</p></>);
function Plain({ i, children }) {
    const [ref, seen] = useInView({ edge: 0.12 });
    return <div ref={ref}><Words i={i} /><div className="mt-8">{children(seen)}</div></div>;
}

/**
 * One check-in, followed from the athlete to the coach to the parent. On a
 * large screen the page holds still while it happens; on a phone the three
 * parts follow one another. What the visitor answers goes with them.
 */
export default function Journey() {
    const box = useRef(null);
    const [step, setStep] = useState(0);
    const [answers, setAnswers] = useState(null);
    const ask = () => window.matchMedia('(min-width: 1024px) and (min-height: 720px) and (prefers-reduced-motion: no-preference)');
    const [held, setHeld] = useState(() => ask().matches);
    const you = React.useMemo(() => answers && visitor(answers), [answers]);

    useEffect(() => {
        const q = ask();
        const turn = () => setHeld(q.matches);
        q.addEventListener?.('change', turn);
        return () => q.removeEventListener?.('change', turn);
    }, []);
    useEffect(() => {
        if (!held) return undefined;
        let raf = 0;
        const read = () => {
            raf = 0;
            const r = box.current.getBoundingClientRect();
            const p = -r.top / (r.height - window.innerHeight);
            setStep(p < 0.3 ? 0 : p < 0.68 ? 1 : 2);
        };
        const on = () => { if (!raf) raf = requestAnimationFrame(read); };
        read();
        window.addEventListener('scroll', on, { passive: true });
        return () => { window.removeEventListener('scroll', on); cancelAnimationFrame(raf); };
    }, [held]);

    const goTo = (i) => {
        if (!held) { document.getElementById(`journey-${i}`)?.scrollIntoView({ behavior: 'smooth', block: 'start' }); return; }
        const r = box.current.getBoundingClientRect();
        window.scrollTo({ top: window.scrollY + r.top + (r.height - window.innerHeight) * [0.05, 0.48, 0.88][i], behavior: 'smooth' });
    };
    const phone = <CheckInPhone onDone={setAnswers} onNext={() => goTo(1)} />;

    if (!held) {
        return (
            <section id="features" className="max-w-[760px] mx-auto px-4 sm:px-8 space-y-24 pb-24">
                <div id="journey-0"><Plain i={0}>{() => phone}</Plain></div>
                <div id="journey-1"><Plain i={1}>{(seen) => <CoachStage you={you} live={seen} />}</Plain></div>
                <div id="journey-2"><Plain i={2}>{(seen) => <ParentStage you={you} live={seen} />}</Plain></div>
            </section>
        );
    }
    const layer = (i, from) => ({
        opacity: step === i ? 1 : 0, visibility: step === i ? 'visible' : 'hidden', transform: step === i ? 'none' : step > i ? 'translateY(-60px) scale(.94)' : from,
        transition: `opacity .4s ease ${step === i ? '.12s' : '0s'}, transform .8s ${EASE}, visibility 0s ${step === i ? '0s' : '.4s'}`,
    });
    return (
        <section id="features" ref={box} style={{ height: '330vh' }} aria-label="From the athlete to the coach to the parent">
            <div className="sticky top-[72px] h-[calc(100vh-72px)] max-w-[1360px] mx-auto px-8 grid grid-cols-[minmax(0,1fr)_minmax(0,1.5fr)] gap-x-14 items-center">
                <div className="relative h-[460px]">
                    {STEPS.map((s, i) => <div key={s[0]} className="absolute inset-x-0 top-0" style={layer(i, 'translateY(60px)')}><Words i={i} /></div>)}
                    <div className="absolute bottom-0 left-0 flex gap-7" role="group" aria-label="Follow the check-in">
                        {STEPS.map((s, i) => (
                            <button key={s[0]} type="button" aria-current={step === i ? 'step' : undefined} onClick={() => goTo(i)} className={`pt-3 w-[104px] text-left border-t-2 font-semibold transition-colors duration-300 ${step === i ? 'border-indigo-400 text-white' : 'border-white/15 text-gray-400 hover:text-white'}`}>{s[0]}</button>
                        ))}
                    </div>
                </div>
                <div className="relative h-[600px]">
                    <div className="absolute inset-0 flex items-center justify-center" style={layer(0)}>{phone}</div>
                    <div className="absolute inset-0 flex flex-col justify-center" style={layer(1, 'translateY(90px) scale(.96)')}><CoachStage you={you} live={step >= 1} /></div>
                    <div className="absolute inset-0 flex items-center justify-center" style={layer(2, 'translateY(90px) scale(.96)')}><ParentStage you={you} live={step === 2} /></div>
                </div>
            </div>
            <p className="sr-only" aria-live="polite">{answers ? `Answered: ${METRICS.map((m) => `${m.label} ${answers[m.key]}`).join(', ')}` : ''}</p>
        </section>
    );
}
