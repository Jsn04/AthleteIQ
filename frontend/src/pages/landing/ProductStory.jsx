import React from 'react';
import CountUp from '../../components/motion/CountUp';
import DrawnLine from '../../components/motion/DrawnLine';
import LitWords from '../../components/motion/LitWords';
import Reveal from '../../components/motion/Reveal';
import ScrollGrow from '../../components/motion/ScrollGrow';
import Answer from './Answer';
import EverySport from './EverySport';
import { Arrow } from './Form';
import Features from './Features';
import SCENES from './squad';

const WRAP = 'cols py-12 md:py-24';
const H2 = 't-title text-ink';
const STEPS = [
    ['Create your academy', 'Two minutes. Add your sports and your squad.'],
    ['Athletes check in', 'Thirty seconds each, before training.'],
    ['You see who needs a word', 'The whole squad sorted, with a reason next to every name.'],
];
const FACTS = [[4, '', 'questions a day'], [0, '', 'devices to buy'], [2, ' min', 'to set up'], [14, ' days', 'free to start']];

export default function ProductStory({ at, onSport, onStart }) {
    return (
        <>
            <section className={WRAP}>
                <LitWords className="t-title lg:col-span-10" text="Most coaches hear about an injury after it happens. AthleteIQ turns thirty second check-ins into a ready to train score and early warnings, so the conversation starts first." />
            </section>

            <section id="features" className={WRAP}>
                <h2 className={`${H2} mb-12`}>Everything a coach<br />checks before training.</h2>
                <Features drills={SCENES[at].drills} />
            </section>

            <section className={WRAP}><Answer /></section>

            <section id="how" className={WRAP}>
                <h2 className={`${H2} mb-12`}>Three steps. No hardware.</h2>
                <ol className="relative grid md:grid-cols-3 gap-x-6 gap-y-12">
                    <li aria-hidden="true" className="hidden md:block absolute left-0 w-[calc((100%+var(--gap))*2/3)] top-8"><DrawnLine className="h-0.5 bg-line" delay={200} duration={1500} /></li>
                    {STEPS.map(([t, text], i) => (
                        <li key={t} className="relative">
                            <Reveal index={i * 3}>
                                <span className="t-sub flex h-16 w-16 items-center justify-center rounded-full border-2 border-soft bg-paper text-ink">{i + 1}</span>
                                <h3 className="t-sub text-ink mt-6">{t}</h3>
                                <p className="text-soft mt-1 md:pr-6">{text}</p>
                            </Reveal>
                        </li>
                    ))}
                </ol>
            </section>

            <section className={WRAP}>
                <h2 className={`${H2} mb-12`}>One app. Fifteen sports.</h2>
                <EverySport at={at} onSport={onSport} />
            </section>

            <section className={WRAP}>
                <ScrollGrow className="relative overflow-hidden rounded-2xl bg-ink py-12">
                    <dl className="grid grid-cols-2 lg:grid-cols-4 gap-x-6 gap-y-12 text-center">
                        {FACTS.map(([n, unit, t]) => <div key={t} className="flex flex-col-reverse"><dt className="text-paper font-semibold mt-1">{t}</dt><dd className="t-title text-paper"><CountUp value={n} suffix={unit} /></dd></div>)}
                    </dl>
                </ScrollGrow>
            </section>

            <section className={WRAP}>
                <h2 className={H2}>Set up your academy<br />in two minutes.</h2>
                <p className="text-soft t-body mt-6 md:col-span-8 lg:col-span-5">Add your squad today, and they can check in before the next session.</p>
                <button type="button" onClick={onStart} className="btn-indigo text-ink font-semibold col-span-4 md:col-span-6 lg:col-span-3 md:col-start-1 lg:col-start-1 py-4 rounded-xl mt-6 flex items-center justify-center gap-2">Create your academy<Arrow /></button>
            </section>
        </>
    );
}
