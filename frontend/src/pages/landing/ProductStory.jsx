import React from 'react';
import LitWords from '../../components/motion/LitWords';
import Reveal from '../../components/motion/Reveal';
import Journey from './Journey';
import SportIcon from './SportIcon';
import SCENES from './squad';
import Tools from './Tools';

const WRAP = 'max-w-[1360px] mx-auto px-4 sm:px-8';
const H2 = 'display text-5xl sm:text-6xl tracking-wide text-gray-100 leading-[.95]';
const STEPS = [
    ['Create your academy', 'It takes two minutes. Add your sports and your squad.'],
    ['Athletes check in', 'Four questions on their own phone, before training.'],
    ['You see who needs a word', 'The whole squad sorted, with a reason next to every name.'],
];

export default function ProductStory({ at, onSport, onStart }) {
    const { sport, word, result, drills } = SCENES[at];
    return (
        <>
            <section className="max-w-5xl mx-auto px-6 py-24 sm:py-32">
                <LitWords className="display text-4xl sm:text-6xl leading-[1.04] tracking-wide text-center" text="Most coaches hear about an injury after it happens. AthleteIQ turns thirty second check-ins into early warnings, so the conversation starts first." />
            </section>
            <Journey />
            <Tools at={at} />

            <section id="how" className={`${WRAP} py-20 sm:py-28`}>
                <h2 className={`${H2} mb-12`}>Three steps. No hardware.</h2>
                <ol className="grid md:grid-cols-3 gap-x-14 gap-y-10">
                    {STEPS.map(([t, text], i) => <li key={t}><Reveal index={i}><span className="display block text-7xl text-indigo-400 leading-none">{i + 1}</span><h3 className="text-xl font-bold text-gray-100 mt-4">{t}</h3><p className="text-gray-400 leading-relaxed mt-1.5 max-w-[38ch]">{text}</p></Reveal></li>)}
                </ol>
            </section>

            <section className={`${WRAP} pb-24 sm:pb-36`}>
                <div className="grid lg:grid-cols-[minmax(0,.8fr)_minmax(0,1.2fr)] gap-x-20 gap-y-12 items-center">
                    <div>
                        <h2 className={H2}>One app.<br />Fifteen sports.</h2>
                        <p key={at} className="fade-in text-gray-300 text-lg leading-relaxed mt-5 max-w-[44ch] min-h-[6rem]">{sport}: check every {word} before training, plan {drills[0].toLowerCase()} around how they feel, and follow {result.name.toLowerCase().replace(/^(\d+) m/, 'the $1 m')} week by week.</p>
                        <button type="button" onClick={onStart} className="btn-indigo text-white font-bold px-8 py-4 rounded-xl mt-6">Create your academy</button>
                    </div>
                    <div className="grid grid-cols-3 sm:grid-cols-5 gap-2" role="group" aria-label="Pick your sport">
                        {SCENES.map((s, i) => (
                            <button key={s.sport} type="button" aria-pressed={at === i} onClick={() => onSport(i)}
                                className={`group flex flex-col items-center gap-3 rounded-xl py-5 text-center transition-colors ${at === i ? 'bg-indigo-600 text-white' : 'text-gray-300 hover:bg-white/[0.05] hover:text-white'}`}>
                                <SportIcon key={at === i ? 'on' : 'off'} draw={at === i} sport={s.sport} size={44} className={at === i ? 'text-white' : 'text-indigo-300'} /><span className="text-sm">{s.sport}</span>
                            </button>
                        ))}
                    </div>
                </div>
            </section>
        </>
    );
}
