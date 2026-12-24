import React from 'react';
import Reveal from '../../components/motion/Reveal';
import LitWords from '../../components/motion/LitWords';
import HoverLight from '../../components/motion/HoverLight';
import Tilt from '../../components/motion/Tilt';
import DrawnLine from '../../components/motion/DrawnLine';
import ScrollGrow from '../../components/motion/ScrollGrow';
import CountUp from '../../components/motion/CountUp';
import ReadinessRing from '../../components/motion/ReadinessRing';
import { useInView } from '../../components/motion/useInView';
import './landing.css';

const FEATURES = [
    { n: '01', icon: '✓', title: '30-second check-in', text: 'Athletes rate energy, sleep, soreness and mood on four sliders, from any phone browser.', tint: 'text-indigo-300' },
    { n: '02', icon: '◔', title: 'One ready to train score', text: 'A single 0 to 100 number per athlete per day, with the reasons sitting beside it.', tint: 'text-green-400' },
    { n: '03', icon: '↗', title: 'Workload and ACWR', text: 'Acute against chronic workload, so a sudden jump in training load shows up before it hurts.', tint: 'text-blue-300' },
    { n: '04', icon: '!', title: 'Injury risk signals', text: 'Wellness, workload and recent history combine into a green, amber or red tier for each athlete.', tint: 'text-amber-300' },
    { n: '05', icon: '♥', title: 'Parent recovery reports', text: 'Parents see a weekly recovery summary and get updates on WhatsApp, with no extra app.', tint: 'text-violet-300' },
    { n: '06', icon: '▤', title: 'Session planner', text: 'Draft a session from how the squad actually feels today, then edit it like any plan.', tint: 'text-indigo-300' },
];

const STEPS = [
    { n: '1', title: 'Create your academy', text: 'Two minutes. Add your sports and your squad.' },
    { n: '2', title: 'Athletes check in', text: 'Thirty seconds each, before training.' },
    { n: '3', title: 'You see who needs a word', text: 'Who is ready to train, workload and risk for the whole squad, sorted.' },
];

const SPORTS = ['Skating', 'Cricket', 'Football', 'Badminton', 'Basketball', 'Tennis', 'Swimming', 'Gymnastics', 'Athletics', 'Gym and fitness'];

function FeatureCard({ f, i }) {
    const [ref, seen] = useInView({ edge: 0.1 });
    return (
        <Reveal index={i % 3}>
            <HoverLight className="h-full rounded-2xl border border-white/[0.07] bg-white/[0.02] p-6">
                <div ref={ref} className="flex items-center justify-between mb-5">
                    <span className={`pop ${seen ? 'in' : ''} flex h-10 w-10 items-center justify-center rounded-xl bg-indigo-500/10 border border-indigo-500/20 text-lg font-black ${f.tint}`}>{f.icon}</span>
                    <span className="display text-indigo-500/50 text-lg tracking-wider">{f.n}</span>
                </div>
                <h3 className="display text-2xl tracking-wider text-white mb-2">{f.title.toUpperCase()}</h3>
                <p className="text-sm leading-relaxed text-gray-500">{f.text}</p>
            </HoverLight>
        </Reveal>
    );
}

export default function ProductStory({ stats, onStart }) {
    const academies = stats && stats.total_academies > 0 ? stats.total_academies : null;
    const athletes = stats && stats.total_athletes > 0 ? stats.total_athletes : null;

    return (
        <div className="relative z-10">
            {/* Statement */}
            <section className="max-w-4xl mx-auto px-6 py-24 sm:py-32 text-center">
                <Reveal><p className="text-indigo-400 text-[11px] uppercase tracking-[0.25em] font-bold mb-6">Why it exists</p></Reveal>
                <LitWords
                    className="display text-4xl sm:text-6xl leading-[1.05] tracking-wide"
                    text="Most coaches hear about an injury after it happens. AthleteIQ turns thirty second check-ins into a ready to train score and early warnings, so the conversation starts first."
                />
            </section>

            {/* Features */}
            <section className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-10 pb-24 sm:pb-32">
                <Reveal className="mb-10 sm:mb-14">
                    <p className="text-indigo-400 text-[11px] uppercase tracking-[0.25em] font-bold mb-3">What you get</p>
                    <h2 className="display text-5xl sm:text-6xl tracking-wider text-white leading-none">EVERYTHING A COACH<br /><span className="shimmer-text">CHECKS BEFORE TRAINING.</span></h2>
                </Reveal>
                <div className="grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
                    {FEATURES.map((f, i) => <FeatureCard key={f.n} f={f} i={i} />)}
                </div>
            </section>

            {/* Readiness */}
            <section className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-10 pb-24 sm:pb-32">
                <div className="grid lg:grid-cols-2 gap-10 lg:gap-20 items-center rounded-3xl border border-white/[0.07] bg-white/[0.02] p-8 sm:p-14 relative overflow-hidden">
                    <div className="orbit absolute -right-40 -top-40 h-[28rem] w-[28rem] rounded-full border border-dashed border-indigo-500/15 pointer-events-none" />
                    <Reveal>
                        <p className="text-indigo-400 text-[11px] uppercase tracking-[0.25em] font-bold mb-3">The number that matters</p>
                        <h2 className="display text-5xl sm:text-6xl tracking-wider text-white leading-none mb-5">A CLEAR ANSWER<br />FOR EVERY ATHLETE.</h2>
                        <p className="text-gray-400 font-light leading-relaxed max-w-md">
                            Green means train as planned. Amber means keep an eye on it. Red means talk to them first. Each score comes with the check-in answers and workload behind it, so you can see why.
                        </p>
                    </Reveal>
                    <Reveal index={2} className="flex justify-center">
                        <Tilt className="rounded-3xl border border-white/[0.08] bg-gray-950/60 p-8 backdrop-blur-sm w-full max-w-xs">
                            <p className="text-gray-600 text-[10px] uppercase tracking-[0.2em] font-bold mb-5 text-center">Sample athlete</p>
                            <div className="flex justify-center"><ReadinessRing value={72} /></div>
                            <div className="mt-6 flex items-center justify-center gap-2 text-green-400 text-xs font-bold uppercase tracking-widest">
                                <span className="h-2 w-2 rounded-full bg-green-400" /> Low risk
                            </div>
                        </Tilt>
                    </Reveal>
                </div>
            </section>

            {/* How it works */}
            <section className="max-w-6xl mx-auto px-6 pb-24 sm:pb-32">
                <Reveal className="mb-12 text-center">
                    <p className="text-indigo-400 text-[11px] uppercase tracking-[0.25em] font-bold mb-3">How it works</p>
                    <h2 className="display text-5xl sm:text-6xl tracking-wider text-white leading-none">THREE STEPS. NO HARDWARE.</h2>
                </Reveal>
                <div className="relative grid md:grid-cols-3 gap-8">
                    <div className="hidden md:block absolute left-[16%] right-[16%] top-6">
                        <DrawnLine className="h-px bg-gradient-to-r from-indigo-500/60 via-violet-400/60 to-blue-400/60" delay={200} duration={1400} />
                    </div>
                    {STEPS.map((s, i) => (
                        <Reveal key={s.n} index={i} className="relative text-center">
                            <div className="mx-auto mb-5 flex h-12 w-12 items-center justify-center rounded-full border border-indigo-500/40 bg-gray-950 display text-2xl text-indigo-300 relative z-10">{s.n}</div>
                            <h3 className="display text-2xl tracking-wider text-white mb-1">{s.title.toUpperCase()}</h3>
                            <p className="text-sm text-gray-500 max-w-[16rem] mx-auto leading-relaxed">{s.text}</p>
                        </Reveal>
                    ))}
                </div>
            </section>

            {/* Sports */}
            <section className="max-w-6xl mx-auto px-6 pb-24 sm:pb-32 text-center">
                <Reveal className="mb-10">
                    <p className="text-indigo-400 text-[11px] uppercase tracking-[0.25em] font-bold mb-3">Built for every sport</p>
                    <h2 className="display text-5xl sm:text-6xl tracking-wider text-white leading-none">ONE APP. FIFTEEN SPORTS<span className="text-indigo-400">+</span></h2>
                </Reveal>
                <div className="flex flex-wrap justify-center gap-3">
                    {SPORTS.map((s, i) => (
                        <Reveal key={s} index={i % 6}>
                            <Tilt max={10} className="rounded-full border border-white/[0.08] bg-white/[0.03] px-5 py-2.5 text-sm font-semibold text-gray-300 hover:border-indigo-500/40 hover:text-white">
                                {s}
                            </Tilt>
                        </Reveal>
                    ))}
                </div>
            </section>

            {/* Live numbers, a band that grows as it is scrolled up */}
            <section className="px-3 sm:px-6 pb-24 sm:pb-32">
                <ScrollGrow className="sweep relative overflow-hidden mx-auto max-w-6xl bg-gradient-to-br from-indigo-600 via-indigo-600 to-violet-600 px-6 py-12 sm:py-16 shadow-[0_30px_80px_-30px_rgba(99,102,241,.6)]">
                    <div className={`grid gap-8 text-center ${academies && athletes ? 'grid-cols-2 sm:grid-cols-4' : 'grid-cols-2'}`}>
                        {academies && <div><p className="display text-6xl sm:text-7xl text-white leading-none"><CountUp value={academies} /></p><p className="mt-2 text-xs uppercase tracking-[0.2em] text-indigo-100/80 font-bold">{academies === 1 ? 'Academy live' : 'Academies live'}</p></div>}
                        {athletes && <div><p className="display text-6xl sm:text-7xl text-white leading-none"><CountUp value={athletes} /></p><p className="mt-2 text-xs uppercase tracking-[0.2em] text-indigo-100/80 font-bold">Athletes tracked</p></div>}
                        <div><p className="display text-6xl sm:text-7xl text-white leading-none"><CountUp value={30} suffix=" sec" /></p><p className="mt-2 text-xs uppercase tracking-[0.2em] text-indigo-100/80 font-bold">Per check-in</p></div>
                        <div><p className="display text-6xl sm:text-7xl text-white leading-none"><CountUp value={15} suffix="+" /></p><p className="mt-2 text-xs uppercase tracking-[0.2em] text-indigo-100/80 font-bold">Sports</p></div>
                    </div>
                </ScrollGrow>
            </section>

            {/* Call to action */}
            <section className="max-w-3xl mx-auto px-6 pb-32 sm:pb-40 text-center">
                <Reveal>
                    <h2 className="display text-5xl sm:text-7xl tracking-wider text-white leading-none mb-5">SET UP YOUR ACADEMY<br /><span className="shimmer-text">IN TWO MINUTES.</span></h2>
                    <p className="text-gray-500 font-light mb-8">Add your squad today, and tomorrow's check-ins are already waiting for you.</p>
                    <button onClick={onStart} className="btn-indigo text-white font-black px-9 py-4 rounded-xl text-sm uppercase tracking-widest">
                        Create your academy →
                    </button>
                </Reveal>
            </section>
        </div>
    );
}
