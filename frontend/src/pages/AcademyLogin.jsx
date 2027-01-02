import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import logo from '../assets/athleteiq_logo.svg';
import { forget } from '../data';
import CountUp from '../components/motion/CountUp';
import RisingWords from '../components/motion/RisingWords';
import Reveal from '../components/motion/Reveal';
import ScrollProgress from '../components/motion/ScrollProgress';
import ProductStory from './landing/ProductStory';
import SignIn from './landing/SignIn';
import SquadBoard from './landing/SquadBoard';
import './landing/landing.css';

const FIGURES = [[30, ' sec', 'for a check-in', 'text-indigo-400'], [15, '', 'sports', 'text-violet-300'], [100, '', 'is fully ready to train', 'text-emerald-400']];

/** The front page: what AthleteIQ is, shown in graphs, with signing in right beside it. */
export default function AcademyLogin() {
    const [tab, setTab] = useState('signin');
    const [sport, setSport] = useState(0);

    useEffect(() => { forget(); }, []);
    const goTo = (id) => (e) => {
        e.preventDefault();
        document.getElementById(id)?.scrollIntoView({ behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
    };
    /** Turns the form to the right side and puts the cursor in it. */
    const openForm = (which) => {
        setTab(which);
        requestAnimationFrame(() => {
            const first = document.getElementById(which === 'signup' ? 'academy-name' : 'academy-email');
            const box = document.getElementById('enter').getBoundingClientRect();
            if (box.top < 72 || box.top > window.innerHeight * 0.5) window.scrollTo({ top: window.scrollY + box.top - 96, behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
            first?.focus({ preventScroll: true });
        });
    };
    const link = 'text-gray-300 hover:text-white text-sm font-semibold transition';

    return (
        <div className="landing min-h-screen bg-gray-950 text-white overflow-x-clip relative">
            <div className="landing-sky" aria-hidden="true" />
            <header className="sticky top-0 z-30 bg-gray-950/85 backdrop-blur-md border-b border-white/[0.06]">
                <nav aria-label="Main" className="max-w-[1280px] mx-auto flex items-center gap-8 px-4 sm:px-8 h-[72px]">
                    <img src={logo} alt="AthleteIQ" className="h-14 w-auto mr-auto" />
                    <a href="#features" onClick={goTo('features')} className={`${link} hidden md:block`}>Features</a>
                    <a href="#how" onClick={goTo('how')} className={`${link} hidden md:block`}>How it works</a>
                    <Link to="/contact" className={`${link} hidden md:block`}>Contact</Link>
                    <span className="flex items-center gap-2 sm:gap-3">
                        <button type="button" onClick={() => openForm('signin')} className="px-4 py-2.5 rounded-xl text-sm font-bold text-white border border-white/15 hover:border-white/40 transition">Sign in</button>
                        <button type="button" onClick={() => openForm('signup')} className="btn-indigo hidden sm:block px-5 py-2.5 rounded-xl text-sm font-bold text-white">Start free</button>
                    </span>
                </nav>
            </header>

            <main>
                <section className="relative max-w-[1280px] mx-auto px-4 sm:px-8 pt-9 sm:pt-14">
                    <div className="grid lg:grid-cols-[minmax(0,1fr)_440px] lg:grid-rows-[auto_1fr] gap-x-20 gap-y-8">
                        <div>
                            <RisingWords className="display hero-title text-white" lines={[['KNOW', 'EVERY'], [{ t: 'ATHLETE.', c: 'shimmer-text' }], ['EVERY', 'SESSION.']]} />
                            <p className="text-gray-300 text-lg sm:text-xl leading-relaxed mt-5 max-w-[46ch]">Built for coaches who want more than gut feel. See who is ready to train, who should go easier, and who to talk to first.</p>
                        </div>
                        <div id="enter" className="lg:col-start-2 lg:row-start-1 lg:row-span-2"><Reveal index={2} y={20}><SignIn tab={tab} onTab={setTab} /></Reveal></div>
                        <dl className="flex gap-x-8 sm:gap-x-14">
                            {FIGURES.map(([n, unit, t, tone]) => <div key={t} className="flex flex-col-reverse justify-end"><dt className="text-gray-400 text-sm sm:text-base mt-1">{t}</dt><dd className={`display text-5xl sm:text-6xl leading-none ${tone}`}><CountUp value={n} suffix={unit} /></dd></div>)}
                        </dl>
                    </div>
                    <Reveal index={4} y={48} className="mt-12 sm:mt-14"><SquadBoard at={sport} onSport={setSport} /></Reveal>
                </section>

                <ProductStory at={sport} onSport={setSport} onStart={() => openForm('signup')} />
            </main>

            <footer className="border-t border-white/[0.06]">
                <div className="max-w-[1280px] mx-auto px-4 sm:px-8 pt-8 pb-14 flex flex-wrap items-center gap-x-8 gap-y-4 text-sm text-gray-400">
                    <span className="mr-auto">© {new Date().getFullYear()} AthleteIQ, India</span>
                    {[['Terms', '/terms'], ['Privacy', '/privacy'], ['Refunds', '/refund'], ['Contact', '/contact']].map(([t, to]) => <Link key={to} to={to} className="hover:text-white transition">{t}</Link>)}
                </div>
            </footer>

            <ScrollProgress />
        </div>
    );
}
