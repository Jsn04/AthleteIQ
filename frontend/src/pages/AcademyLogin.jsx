import React, { useEffect, useState } from 'react';
import axios from 'axios';
import { Link } from 'react-router-dom';
import logo from '../assets/athleteiq_logo.svg';
import API_BASE_URL from '../config';
import { forget } from '../data';
import RisingWords from '../components/motion/RisingWords';
import Reveal from '../components/motion/Reveal';
import ScrollProgress from '../components/motion/ScrollProgress';
import Preview from './landing/Preview';
import ProductStory from './landing/ProductStory';
import SignIn from './landing/SignIn';
import './landing/landing.css';

/** The front page: what AthleteIQ is, shown with the coach's own dashboard. Signing in is a pop-up. */
export default function AcademyLogin() {
    const [box, setBox] = useState(null); // 'signin', 'signup' or nothing
    const [stats, setStats] = useState(null);

    useEffect(() => { forget(); }, []);
    useEffect(() => {
        axios.get(`${API_BASE_URL}/auth/founding-status`).then((res) => setStats(res.data)).catch(() => setStats(null));
    }, []);

    const goTo = (id) => (e) => {
        e.preventDefault();
        document.getElementById(id)?.scrollIntoView({ behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
    };
    const link = 'text-gray-300 hover:text-white text-sm font-semibold transition';

    return (
        <div className="landing min-h-screen bg-gray-950 text-white overflow-x-clip">
            <header className="sticky top-0 z-30 bg-gray-950/85 backdrop-blur-md border-b border-white/[0.06]">
                <nav aria-label="Main" className="max-w-[1360px] mx-auto flex items-center gap-8 px-4 sm:px-8 h-[72px]">
                    <img src={logo} alt="AthleteIQ" className="h-14 w-auto mr-auto" />
                    <a href="#features" onClick={goTo('features')} className={`${link} hidden md:block`}>Features</a>
                    <a href="#how" onClick={goTo('how')} className={`${link} hidden md:block`}>How it works</a>
                    <Link to="/contact" className={`${link} hidden md:block`}>Contact</Link>
                    <span className="flex items-center gap-2 sm:gap-3">
                        <button type="button" onClick={() => setBox('signin')} className="px-4 py-2.5 rounded-xl text-sm font-bold text-white border border-white/15 hover:border-white/40 transition">Sign in</button>
                        <button type="button" onClick={() => setBox('signup')} className="btn-indigo hidden sm:block px-5 py-2.5 rounded-xl text-sm font-bold text-white">Start free</button>
                    </span>
                </nav>
            </header>

            <main>
                <section className="max-w-[1360px] mx-auto px-4 sm:px-8 pt-10 sm:pt-14">
                    <RisingWords className="display hero-title text-white" lines={[['KNOW', 'EVERY', { t: 'ATHLETE.', c: 'shimmer-text' }], ['EVERY', 'SESSION.']]} />
                    <div className="grid lg:grid-cols-[1fr_auto] gap-6 items-end mt-5 mb-10 sm:mb-12">
                        <Reveal index={4} y={16}>
                            <p className="text-gray-300 text-lg sm:text-xl leading-relaxed max-w-2xl">
                                Athletes check in for 30 seconds before training. You see who is ready, who should go easier and who to talk to first.
                            </p>
                        </Reveal>
                        <Reveal index={5} y={16} className="flex flex-wrap gap-3">
                            <button type="button" onClick={() => setBox('signup')} className="btn-indigo px-7 py-4 rounded-xl font-bold text-white">Create your academy</button>
                            <a href="#how" onClick={goTo('how')} className="px-7 py-4 rounded-xl font-bold text-white border border-white/15 hover:border-white/40 transition">See how it works</a>
                        </Reveal>
                    </div>
                    <Reveal index={6} y={48}><Preview /></Reveal>
                </section>

                <ProductStory stats={stats} onStart={() => setBox('signup')} />
            </main>

            <footer className="border-t border-white/[0.06]">
                <div className="max-w-[1360px] mx-auto px-4 sm:px-8 pt-8 pb-14 flex flex-wrap items-center gap-x-8 gap-y-4 text-sm text-gray-400">
                    <span className="mr-auto">© {new Date().getFullYear()} AthleteIQ, India</span>
                    {[['Terms', '/terms'], ['Privacy', '/privacy'], ['Refunds', '/refund'], ['Contact', '/contact']].map(([t, to]) => <Link key={to} to={to} className="hover:text-white transition">{t}</Link>)}
                </div>
            </footer>

            <ScrollProgress />
            {box && <SignIn tab={box} onTab={setBox} onClose={() => setBox(null)} />}
        </div>
    );
}
