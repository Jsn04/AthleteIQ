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
import GridOverlay from './landing/GridOverlay';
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
                <nav aria-label="Main" className="cols h-[72px]"><div className="flex items-center gap-6">
                    <img src={logo} alt="AthleteIQ" className="front-logo h-14 w-auto mr-auto" />
                    <a href="#features" onClick={goTo('features')} className={`${link} hidden md:block`}>Features</a>
                    <a href="#how" onClick={goTo('how')} className={`${link} hidden md:block`}>How it works</a>
                    <Link to="/contact" className={`${link} hidden md:block`}>Contact</Link>
                    <button type="button" onClick={() => openForm('signin')} className={`${link} py-4`}>Sign in</button>
                    {past && <button type="button" onClick={() => openForm('signup')} className="btn-indigo hidden sm:block px-4 py-2 rounded-xl text-sm font-bold text-white">Start free</button>}
                </div></nav>
            </header>

            <main>
                <section className="first-screen cols relative">
                    <div className="hero-fit"><RisingWords className="display hero-title text-white" lines={[['KNOW', 'EVERY', { t: 'ATHLETE.', c: 'shimmer-text' }], ['EVERY', 'SESSION.']]} /></div>
                    <p className="text-gray-300 text-lg sm:text-xl leading-relaxed mt-6 md:mt-12 md:col-span-8 lg:col-span-5">See who is ready to train, who should go easier, and who to talk to first.</p>
                    <button ref={main} type="button" onClick={() => openForm('signup')} className="btn-indigo col-span-2 md:col-span-4 md:col-start-1 lg:col-span-2 lg:col-start-1 py-4 rounded-xl text-lg font-bold text-white mt-6 md:mt-12">Start free</button>
                </section>

                <section className="cols relative pb-12 md:pb-24">
                        <p className="text-gray-300 text-lg sm:text-xl leading-relaxed lg:col-span-4 lg:self-end">Built for coaches who want more than gut feel.</p>
                        <dl className="grid grid-cols-2 md:grid-cols-3 gap-6 mt-6 lg:mt-0 lg:col-start-7 lg:col-span-6">
                            {FIGURES.map(([n, unit, t, tone]) => <div key={t} className="flex flex-col-reverse justify-end"><dt className="text-gray-400 text-sm sm:text-base mt-1">{t}</dt><dd className={`display text-5xl sm:text-6xl leading-none ${tone}`}><CountUp value={n} suffix={unit} /></dd></div>)}
                        </dl>
                    <Reveal index={1} y={48} className="mt-12"><SquadBoard at={sport} onSport={setSport} /></Reveal>
                </section>

                <ProductStory at={sport} onSport={setSport} onStart={() => openForm('signup')} />
            </main>

            <footer className="border-t border-white/[0.06]">
                <div className="cols py-12 text-sm text-gray-400"><div className="flex flex-wrap items-center gap-x-6 gap-y-4">
                    <span className="w-full sm:w-auto mr-auto">© {new Date().getFullYear()} AthleteIQ, India</span>
                    {[['Terms', '/terms'], ['Privacy', '/privacy'], ['Refunds', '/refund'], ['Contact', '/contact']].map(([t, to]) => <Link key={to} to={to} className="hover:text-white transition">{t}</Link>)}
                </div></div>
            </footer>

            <dialog ref={door} id="enter" aria-label="Sign in or create your academy" className="entry" onMouseDown={(e) => { if (e.target === door.current) door.current.close(); }}>
                <div className="relative">
                    <SignIn tab={tab} onTab={setTab} />
                    <button type="button" aria-label="Close" onClick={() => door.current.close()} className="absolute right-3 top-3 h-11 w-11 flex items-center justify-center rounded-lg text-gray-400 hover:text-white transition"><svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true"><path d="M3 3l12 12M15 3L3 15" /></svg></button>
                </div>
            </dialog>

            <ScrollProgress />
            {process.env.NODE_ENV === 'development' && <GridOverlay />}
        </div>
    );
}
