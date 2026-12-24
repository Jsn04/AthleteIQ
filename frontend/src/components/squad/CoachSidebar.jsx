import React from 'react';
import { Link } from 'react-router-dom';
import logo from '../../assets/athleteiq_logo.svg';

const ICONS = {
    password: 'M6 11h12v9H6zM8.5 11V7.5a3.5 3.5 0 0 1 7 0V11',
    dashboard: 'M4 13h6V4H4v9zm0 7h6v-5H4v5zm10 0h6v-9h-6v9zm0-16v5h6V4h-6z',
    performance: 'M3 17l6-6 4 4 8-9M15 6h6v6',
    athletes: 'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zm-6.5 8.5c0-3.3 2.9-5.5 6.5-5.5s6.5 2.2 6.5 5.5M16 4.6a3.5 3.5 0 0 1 0 6M18 14.4c2.1.8 3.5 2.6 3.5 5.1',
};

/** The coach's pages. A bar down the side, or tabs on a phone. */
export default function CoachSidebar({ page, attention = 0, total, onPassword }) {
    const item = (key, label, to, badge, tone) => {
        const on = page === key;
        return (
            <Link key={key} to={to} aria-current={on ? 'page' : undefined}
                className={`flex-1 lg:flex-none flex items-center justify-center lg:justify-start gap-2 sm:gap-3 px-2 sm:px-4 py-3 rounded-xl text-xs sm:text-sm font-bold transition ${on
                    ? 'bg-indigo-600 text-white' : 'text-gray-400 hover:text-white hover:bg-gray-800'}`}>
                <svg viewBox="0 0 24 24" width="19" height="19" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" className="hidden sm:block shrink-0" aria-hidden="true"><path d={ICONS[key]} /></svg>
                <span>{label}</span>
                {badge != null && badge !== 0 && (
                    <span className={`lg:ml-auto text-xs font-black px-2 py-0.5 rounded-full ${on ? 'bg-white/20 text-white' : tone}`}>{badge}</span>
                )}
            </Link>
        );
    };
    return (
        <aside className="lg:w-60 lg:shrink-0 lg:h-screen lg:sticky lg:top-0 lg:border-r lg:border-gray-800 px-4 pt-4 lg:p-5">
            <img src={logo} alt="AthleteIQ" className="hidden lg:block h-16 w-auto" />
            <p className="hidden lg:block text-gray-400 text-sm font-bold px-2 mt-1 mb-6 truncate">{localStorage.getItem('academyName') || 'Academy'}</p>
            <nav aria-label="Coach pages" className="flex lg:flex-col gap-1.5 bg-gray-800/50 lg:bg-transparent p-1 lg:p-0 rounded-2xl">
                {item('dashboard', 'Dashboard', '/dashboard', attention, 'bg-rose-500/15 text-rose-300')}
                {item('performance', 'Performance', '/dashboard?view=performance')}
                {item('athletes', 'Athletes', '/dashboard?view=athletes', total, 'bg-gray-700 text-gray-300')}
            </nav>
            {onPassword && (
                <button type="button" onClick={onPassword} className="hidden lg:flex w-full items-center gap-3 px-4 py-3 mt-1.5 rounded-xl text-sm font-bold text-gray-400 hover:text-white hover:bg-gray-800 transition">
                    <svg viewBox="0 0 24 24" width="19" height="19" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d={ICONS.password} /></svg>
                    Password
                </button>
            )}
        </aside>
    );
}
