import React from 'react';
import CountUp from '../../components/motion/CountUp';
import DrawnLine from '../../components/motion/DrawnLine';
import LitWords from '../../components/motion/LitWords';
import Reveal from '../../components/motion/Reveal';
import ScrollGrow from '../../components/motion/ScrollGrow';
import Answer from './Answer';
import EverySport from './EverySport';
import Features from './Features';
import SCENES from './squad';

const WRAP = 'max-w-[1280px] mx-auto px-4 sm:px-8';
const H2 = 'display text-5xl sm:text-7xl tracking-wide text-white leading-[.94]';
const STEPS = [
    ['Create your academy', 'Two minutes. Add your sports and your squad.'],
    ['Athletes check in', 'Thirty seconds each, before training.'],
    ['You see who needs a word', 'The whole squad sorted, with a reason next to every name.'],
];
const FACTS = [[4, '', 'questions a day'], [0, '', 'devices to buy'], [2, ' min', 'to set up'], [14, ' days', 'free to start']];

export default function ProductStory({ at, onSport, onStart }) {
    return (
        <>
            <section className="max-w-5xl mx-auto px-6 py-28 sm:py-40">
                <LitWords className="display text-4xl sm:text-6xl leading-[1.04] tracking-wide text-center [text-wrap:balance]" text="Most coaches hear about an injury after it happens. AthleteIQ turns thirty second check-ins into a ready to train score and early warnings, so the conversation starts first." />
            </section>

            <section id="features" className={WRAP}>
                <h2 className={`${H2} mb-10 sm:mb-14`}>Everything a coach<br /><span className="shimmer-text">checks before training.</span></h2>
                <Features drills={SCENES[at].drills} />
            </section>

            <section className={`${WRAP} py-24 sm:py-36`}><Answer /></section>

            <section id="how" className={WRAP}>
                <h2 className={`${H2} text-center mb-14`}>Three steps. No hardware.</h2>
                <ol className="relative grid md:grid-cols-3 gap-x-10 gap-y-12">
                    <li aria-hidden="true" className="hidden md:block absolute left-[16.6%] right-[16.6%] top-8"><DrawnLine className="h-0.5 bg-indigo-500" delay={200} duration={1500} /></li>
                    {STEPS.map(([t, text], i) => (
                        <li key={t} className="relative text-center">
                            <Reveal index={i * 3}>
                                <span className="display mx-auto flex h-16 w-16 items-center justify-center rounded-full border-2 border-indigo-500 bg-gray-950 text-4xl text-white pt-1">{i + 1}</span>
                                <h3 className="display text-3xl tracking-wide text-white mt-6">{t}</h3>
                                <p className="text-gray-400 leading-relaxed mt-1 max-w-[30ch] mx-auto">{text}</p>
                            </Reveal>
                        </li>
                    ))}
                </ol>
            </section>

            <section className={`${WRAP} py-24 sm:py-36`}>
                <h2 className={`${H2} text-center mb-10`}>One app. Fifteen sports.</h2>
                <EverySport at={at} onSport={onSport} />
            </section>

            <section className="px-4 sm:px-8">
                <ScrollGrow className="sweep relative overflow-hidden mx-auto max-w-[1216px] bg-gradient-to-br from-indigo-600 via-indigo-600 to-violet-600 px-6 py-12 sm:py-16">
                    <dl className="grid grid-cols-2 lg:grid-cols-4 gap-y-10 text-center">
                        {FACTS.map(([n, unit, t]) => <div key={t} className="flex flex-col-reverse"><dt className="text-indigo-100 font-semibold mt-1">{t}</dt><dd className="display text-6xl sm:text-8xl text-white leading-none"><CountUp value={n} suffix={unit} /></dd></div>)}
                    </dl>
                </ScrollGrow>
            </section>

            <section className="max-w-3xl mx-auto px-6 py-28 sm:py-40 text-center">
                <h2 className={H2}>Set up your academy<br /><span className="shimmer-text">in two minutes.</span></h2>
                <p className="text-gray-300 text-lg mt-5">Add your squad today, and they can check in before the next session.</p>
                <button type="button" onClick={onStart} className="btn-indigo text-white font-bold px-9 py-4 rounded-xl mt-8">Create your academy</button>
            </section>
        </>
    );
}
