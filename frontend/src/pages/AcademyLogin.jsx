import React, { useEffect, useRef, useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import logo from '../assets/athleteiq_logo_short.svg';
import { forget } from '../data';
import CountUp from '../components/motion/CountUp';
import LetterReveal from '../components/motion/LetterReveal';
import Pinned from '../components/motion/Pinned';
import usePress from '../components/motion/usePress';
import { prefersStill } from '../components/motion/useInView';
import ScrollProgress from '../components/motion/ScrollProgress';
import { Arrow } from './landing/Form';
import HeroFan from './landing/HeroFan';
import ProductStory from './landing/ProductStory';
import SignIn from './landing/SignIn';
import SquadBoard from './landing/SquadBoard';
import GridOverlay from './landing/GridOverlay';
import leaving from './landing/leaving';
import './landing/landing.css';

const FIGURES = [[30, ' sec', 'for a check-in'], [15, '', 'sports'], [100, '', 'is fully ready to train']];

/** The front page: one headline and one button first, then AthleteIQ shown in graphs. Signing in opens over it. */
export default function AcademyLogin() {
    const [tab, setTab] = useState('signin');
    const [sport, setSport] = useState(0);
    const [past, setPast] = useState(false);
    const door = useRef(null);
    const main = useRef(null);
    const page = useRef(null);
    const [moving] = useState(() => !prefersStill());
    const { state } = useLocation();

    usePress();
    useEffect(() => { forget(); }, []);
    useEffect(() => (moving ? leaving(page.current) : undefined), [moving]);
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
    const link = 'text-soft hover:text-ink t-label font-semibold transition';

    return (
        <div ref={page} className={`landing front min-h-screen bg-paper text-ink overflow-x-clip relative isolate ${moving ? 'moving' : ''}`}>
            {moving && (
                <div className="sky" aria-hidden="true">
                    <svg className="sky-beat" viewBox="0 0 1000 1000" preserveAspectRatio="none" fill="none"><path className="hidden lg:block" d="M0 940H610L668 190L742 985L812 420L850 940H1000" vectorEffect="non-scaling-stroke" /><path className="lg:hidden" d="M0 940H560L650 580L760 985L850 640L900 940H1000" vectorEffect="non-scaling-stroke" /></svg>
                    <div className="sky-light" />
                </div>
            )}
            <header className="sticky top-0 z-30 bg-paper border-b border-line">
                <nav aria-label="Main" className="cols h-[72px]"><div className="flex items-center gap-6">
                    <img src={logo} alt="AthleteIQ" className="h-12 sm:h-14 w-auto mr-auto" />
                    <a href="#features" onClick={goTo('features')} className={`${link} hidden md:block`}>Features</a>
                    <a href="#how" onClick={goTo('how')} className={`${link} hidden md:block`}>How it works</a>
                    <Link to="/contact" className={`${link} hidden md:block`}>Contact</Link>
                    <button type="button" onClick={() => openForm('signin')} className={`${link} py-4`}>Sign in</button>
                    {past && <button type="button" onClick={() => openForm('signup')} className="btn-indigo hidden sm:flex items-center gap-2 px-4 py-2 rounded-xl t-label font-semibold text-ink">Start free<Arrow /></button>}
                </div></nav>
            </header>

            <main>
                <section className="first-screen cols relative">
                    <div className="hero-fit lg:col-span-7"><LetterReveal className="t-headline text-ink" lines={[['KNOW', 'EVERY', { t: 'ATHLETE.', c: 'pl-[.04em]' }], ['EVERY', 'SESSION.']]} /></div>
                    <p className="text-soft t-body mt-6 md:mt-12 md:col-span-7 lg:col-span-4">See who is ready to train, who should go easier, and who to talk to first.</p>
                    <button ref={main} type="button" onClick={() => openForm('signup')} className="btn-indigo col-span-2 md:col-span-4 md:col-start-1 lg:col-span-2 lg:col-start-1 py-4 rounded-xl t-body font-semibold text-ink mt-6 md:mt-12 flex items-center justify-center gap-2">Start free<Arrow /></button>
                    <HeroFan className="hero-fan" />
                    <div className="scroll-down">
                        <a href="#squad" onClick={goTo('squad')} className="flex items-center gap-2 rounded-full border border-soft bg-paper px-6 h-11 t-label font-semibold text-ink hover:border-ink">Scroll down
                            <svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="M8 3v10M4 9l4 4 4-4" /></svg>
                        </a>
                    </div>
                </section>

                <div className="day">
                <section id="squad" className="cols relative pt-12 md:pt-24 pb-12 md:pb-24">
                        <p className="text-soft t-body lg:col-span-4 lg:self-end">Built for coaches who want more than gut feel.</p>
                        <dl className="grid grid-cols-2 md:grid-cols-3 gap-6 mt-6 lg:mt-0 lg:col-start-7 lg:col-span-6">
                            {FIGURES.map(([n, unit, t]) => <div key={t} className="flex flex-col-reverse justify-end"><dt className="text-soft t-label mt-1">{t}</dt><dd className="t-title"><CountUp value={n} suffix={unit} /></dd></div>)}
                        </dl>
                    <Pinned steps={6} className="mt-12">{(step) => <SquadBoard at={sport} onSport={setSport} step={step} />}</Pinned>
                </section>

                <ProductStory at={sport} onSport={setSport} onStart={() => openForm('signup')} />
                </div>
            </main>

            <footer className="day border-t border-line">
                <div className="cols py-12 t-label text-soft"><div className="flex flex-wrap items-center gap-x-6 gap-y-4">
                    <span className="w-full sm:w-auto mr-auto">© {new Date().getFullYear()} AthleteIQ, India</span>
                    {[['Terms', '/terms'], ['Privacy', '/privacy'], ['Refunds', '/refund'], ['Contact', '/contact']].map(([t, to]) => <Link key={to} to={to} className="hover:text-ink transition">{t}</Link>)}
                </div></div>
            </footer>

            <dialog ref={door} id="enter" aria-label="Sign in or create your academy" className="entry" onMouseDown={(e) => { if (e.target === door.current) door.current.close(); }}>
                <div className="relative">
                    <SignIn tab={tab} onTab={setTab} />
                    <button type="button" aria-label="Close" onClick={() => door.current.close()} className="absolute right-3 top-3 h-11 w-11 flex items-center justify-center rounded-lg text-soft hover:text-ink transition"><svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true"><path d="M3 3l12 12M15 3L3 15" /></svg></button>
                </div>
            </dialog>

            <ScrollProgress />
            {process.env.NODE_ENV === 'development' && <GridOverlay />}
        </div>
    );
}
