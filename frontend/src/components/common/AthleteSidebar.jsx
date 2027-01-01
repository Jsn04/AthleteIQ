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
    logout: 'M14 4H5v16h9M10 12h11M17.5 8.5 21 12l-3.5 3.5',
};

/**
 * The athlete's way around: a bar down the side, or a row to swipe on a
 * phone. Each item is { key, label, to } or { key, label, onClick }.
 */
export default function AthleteSidebar({ items, onLogout, label = 'Athlete pages' }) {
    // On a phone the menu is a row to swipe: the page you are on must be in sight.
    const bar = useRef(null);
    useEffect(() => {
        const on = bar.current?.querySelector('[aria-current]');
        if (on) bar.current.scrollLeft = on.offsetLeft - bar.current.offsetLeft - 16;
    }, []);
    const row = ({ key, label, to, onClick, current, main }) => {
        const look = `flex items-center gap-3 px-4 py-3 rounded-xl text-sm font-bold whitespace-nowrap shrink-0 lg:w-full text-left transition ${current
            ? 'bg-indigo-600 text-white'
            : main ? 'bg-emerald-600 hover:bg-emerald-500 text-white'
                : key === 'logout' ? 'text-gray-400 hover:text-rose-400 hover:bg-gray-800' : 'text-gray-300 hover:text-white hover:bg-gray-800'}`;
        const inside = (
            <>
                <svg viewBox="0 0 24 24" width="19" height="19" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" className="shrink-0" aria-hidden="true"><path d={ICONS[key]} /></svg>
                {label}
            </>
        );
        return to
            ? <Link key={key} to={to} aria-current={current ? 'page' : undefined} className={look}>{inside}</Link>
            : <button key={key} type="button" onClick={onClick} className={look}>{inside}</button>;
    };
    return (
        <aside className="lg:w-64 lg:shrink-0 lg:h-screen lg:sticky lg:top-0 lg:border-r lg:border-gray-800 px-4 pt-3 lg:p-5 lg:flex lg:flex-col">
            <img src={logo} alt="AthleteIQ" className="h-16 w-auto lg:mb-5" />
            <nav ref={bar} aria-label={label} className="flex lg:flex-col gap-1.5 overflow-x-auto lg:overflow-visible lg:flex-1 pb-2 lg:pb-0">
                {items.map(row)}
                <span className="hidden lg:block flex-1" />
                {row({ key: 'logout', label: 'Logout', onClick: onLogout })}
            </nav>
        </aside>
    );
}
