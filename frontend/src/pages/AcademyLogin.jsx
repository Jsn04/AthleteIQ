import React, { useEffect, useRef, useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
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

/** The front page: one headline and one button first, then AthleteIQ shown in graphs. Signing in opens over it. */
export default function AcademyLogin() {
    const [tab, setTab] = useState('signin');
    const [sport, setSport] = useState(0);
    const [past, setPast] = useState(false);
    const door = useRef(null);
    const main = useRef(null);
    const { state } = useLocation();

    useEffect(() => { forget(); }, []);
    const goTo = (id) => (e) => {
        e.preventDefault();
        document.getElementById(id)?.scrollIntoView({ behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
    };
    /** Opens the form on the right side, with the cursor in it. */
    const openForm = (which) => {
        setTab(which);
        if (!door.current.open) door.current.showModal();
        requestAnimationFrame(() => document.getElementById(which === 'signup' ? 'academy-name' : 'academy-email')?.focus());
    };
    // Somebody sent here from inside the app came to sign in.
    useEffect(() => { if (state?.signIn) openForm('signin'); }, [state]);
    // The menu gets its button once the main one has scrolled away.
    useEffect(() => {
        const io = new IntersectionObserver(([e]) => setPast(!e.isIntersecting && e.boundingClientRect.top < 72), { rootMargin: '-72px 0px 0px' });
        io.observe(main.current);
        return () => io.disconnect();
    }, []);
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
                    <button type="button" onClick={() => openForm('signin')} className={`${link} py-3`}>Sign in</button>
                    {past && <button type="button" onClick={() => openForm('signup')} className="btn-indigo hidden sm:block px-5 py-2.5 rounded-xl text-sm font-bold text-white">Start free</button>}
                </nav>
            </header>

            <main>
                <section className="first-screen relative max-w-[1280px] mx-auto px-4 sm:px-8 flex flex-col justify-center">
                    <RisingWords className="display hero-title text-white" lines={[['KNOW', 'EVERY', { t: 'ATHLETE.', c: 'shimmer-text' }], ['EVERY', 'SESSION.']]} />
                    <p className="text-gray-300 text-lg sm:text-xl leading-relaxed mt-8 sm:mt-10 max-w-[40ch]">See who is ready to train, who should go easier, and who to talk to first.</p>
                    <button ref={main} type="button" onClick={() => openForm('signup')} className="btn-indigo self-start px-10 py-5 rounded-xl text-lg font-bold text-white mt-8 sm:mt-10">Start free</button>
                </section>

                <section className="relative max-w-[1280px] mx-auto px-4 sm:px-8">
                    <div className="flex flex-wrap items-end justify-between gap-x-14 gap-y-8">
                        <p className="text-gray-300 text-lg sm:text-xl leading-relaxed max-w-[26ch]">Built for coaches who want more than gut feel.</p>
                        <dl className="flex gap-x-8 sm:gap-x-14">
                            {FIGURES.map(([n, unit, t, tone]) => <div key={t} className="flex flex-col-reverse justify-end"><dt className="text-gray-400 text-sm sm:text-base mt-1">{t}</dt><dd className={`display text-5xl sm:text-6xl leading-none ${tone}`}><CountUp value={n} suffix={unit} /></dd></div>)}
                        </dl>
                    </div>
                    <Reveal index={1} y={48} className="mt-12 sm:mt-14"><SquadBoard at={sport} onSport={setSport} /></Reveal>
                </section>

                <ProductStory at={sport} onSport={setSport} onStart={() => openForm('signup')} />
            </main>

            <footer className="border-t border-white/[0.06]">
                <div className="max-w-[1280px] mx-auto px-4 sm:px-8 pt-8 pb-14 flex flex-wrap items-center gap-x-8 gap-y-4 text-sm text-gray-400">
                    <span className="mr-auto">© {new Date().getFullYear()} AthleteIQ, India</span>
                    {[['Terms', '/terms'], ['Privacy', '/privacy'], ['Refunds', '/refund'], ['Contact', '/contact']].map(([t, to]) => <Link key={to} to={to} className="hover:text-white transition">{t}</Link>)}
                </div>
            </footer>

            <dialog ref={door} id="enter" aria-label="Sign in or create your academy" className="entry" onMouseDown={(e) => { if (e.target === door.current) door.current.close(); }}>
                <div className="relative">
                    <SignIn tab={tab} onTab={setTab} />
                    <button type="button" aria-label="Close" onClick={() => door.current.close()} className="absolute right-3 top-3 h-11 w-11 flex items-center justify-center rounded-lg text-gray-400 hover:text-white transition"><svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true"><path d="M3 3l12 12M15 3L3 15" /></svg></button>
                </div>
            </dialog>

            <ScrollProgress />
        </div>
    );
}
