import React, { useEffect, useRef } from 'react';
import { Link } from 'react-router-dom';
import logo from '../../assets/athleteiq_logo.svg';

const ICONS = {
    home: 'M4 11.5 12 5l8 6.5V20h-5.5v-5h-5v5H4z',
    checkin: 'M13 2 4 14h7l-1 8 9-12h-7z',
    vitals: 'M3 12h4l2.5-6 4.5 12 2.5-6H21',
    meditate: 'M12 7.5a2.2 2.2 0 1 0 0-4.4 2.2 2.2 0 0 0 0 4.4zM12 10v5M6 13l6-3 6 3M4 19c3 1.6 5.5-1 8-4 2.5 3 5 5.6 8 4',
    messages: 'M4 5h16v11H9l-5 4z',
    profile: 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4.5 20c0-3.6 3.4-6 7.5-6s7.5 2.4 7.5 6',
    report: 'M6 3h9l4 4v14H6zM15 3v4h4M9.5 17v-4M12.5 17v-6M15.5 17v-2',
    recovery: 'M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0 1 12 7.2 4.3 4.3 0 0 1 19.5 10c0 5.4-7.5 10-7.5 10z',
    planner: 'M5 5h14v15H5zM5 10h14M9 3v4M15 3v4',
    performance: 'M3 17l6-6 4 4 8-9M15 6h6v6',
    athletes: 'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zm-6.5 8.5c0-3.3 2.9-5.5 6.5-5.5s6.5 2.2 6.5 5.5M16 4.6a3.5 3.5 0 0 1 0 6M18 14.4c2.1.8 3.5 2.6 3.5 5.1',
    manage: 'M10 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zM3 19.5c0-3.3 3.1-5.5 7-5.5 1.6 0 3 .4 4.2 1M18 14v6M15 17h6',
    log: 'M6 3h12v18H6zM9.5 8h5M9.5 12h5M9.5 16h3',
    academy: 'M4 20V9l8-5 8 5v11zM10 20v-6h4v6',
    password: 'M6 11h12v9H6zM8.5 11V7.5a3.5 3.5 0 0 1 7 0V11',
    logout: 'M14 4H5v16h9M10 12h11M17.5 8.5 21 12l-3.5 3.5',
};

/**
 * The athlete's way around: a bar down the side, or a row to swipe on a
 * phone. Each item is { key, label, to } or { key, label, onClick }, and may
 * have a `badge` count (`alert` when that many need a look).
 */
export default function AthleteSidebar({ items, onLogout, label = 'Athlete pages', under }) {
    // On a phone the menu is a row to swipe: the page you are on must be in sight.
    const bar = useRef(null);
    useEffect(() => {
        const on = bar.current?.querySelector('[aria-current]');
        if (on) bar.current.scrollLeft = on.offsetLeft - bar.current.offsetLeft - 16;
    }, []);
    const row = ({ key, label, to, onClick, current, main, badge, alert }) => {
        const look = `flex items-center gap-3 px-4 py-3 rounded-xl text-sm font-bold whitespace-nowrap shrink-0 lg:w-full text-left transition ${current
            ? 'bg-indigo-600 text-white'
            : main ? 'border border-indigo-500/60 bg-indigo-500/15 hover:bg-indigo-500/25 text-white'
                : key === 'logout' ? 'text-gray-400 hover:text-rose-400 hover:bg-gray-800' : 'text-gray-300 hover:text-white hover:bg-gray-800'}`;
        const inside = (
            <>
                <svg viewBox="0 0 24 24" width="19" height="19" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" className="shrink-0" aria-hidden="true"><path d={ICONS[key]} /></svg>
                {label}
                {!!badge && <span className={`lg:ml-auto text-xs font-black px-2 py-0.5 rounded-full ${current ? 'bg-white/20 text-white' : alert ? 'bg-amber-500/15 text-amber-300' : 'bg-gray-700 text-gray-200'}`}>{badge}</span>}
            </>
        );
        return to
            ? <Link key={key} to={to} aria-current={current ? 'page' : undefined} className={look}>{inside}</Link>
            : <button key={key} type="button" onClick={onClick} className={look}>{inside}</button>;
    };
    return (
        <aside className="lg:w-64 lg:shrink-0 lg:h-screen lg:sticky lg:top-0 lg:border-r lg:border-gray-800 px-4 pt-3 lg:p-5 lg:flex lg:flex-col lg:overflow-y-auto">
            <img src={logo} alt="AthleteIQ" className={`h-16 w-auto ${under ? '' : 'lg:mb-5'}`} />
            {under && <p className="hidden lg:block text-gray-400 text-sm font-bold px-2 mt-1 mb-5 truncate">{under}</p>}
            <nav ref={bar} aria-label={label} className="flex lg:flex-col gap-1.5 overflow-x-auto lg:overflow-visible lg:flex-1 pb-2 lg:pb-0">
                {items.map(row)}
                <span className="hidden lg:block flex-1" />
                {row({ key: 'logout', label: 'Logout', onClick: onLogout })}
            </nav>
        </aside>
    );
}
