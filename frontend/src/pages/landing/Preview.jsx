import React, { useEffect, useRef } from 'react';
import Overview from '../../components/squad/Overview';

// A made-up squad: name, energy, sleep, soreness, mood (null = no check-in), ready, injury risk.
const SQUAD = [
    ['Aarav Deshmukh', [3, 3, 8, 5], 41, 66], ['Ira Kulkarni', [5, 4, 7, 6], 55, 52], ['Kabir Sethi', [6, 4, 5, 4], 57, 33],
    ['Meher Gill', [8, 8, 3, 8], 82, 18], ['Rohan Pillai', [7, 7, 4, 8], 74, 25], ['Tara Bose', [9, 8, 2, 9], 88, 12],
    ['Vihaan Shetty', [7, 8, 4, 7], 76, 22], ['Anaya Joshi', [8, 7, 3, 8], 80, 20], ['Yash Thakur', [7, 6, 4, 7], 71, 28],
    ['Diya Menon', null, 69, 31], ['Neel Chavan', null, 72, 24], ['Sara Khanna', [8, 9, 2, 8], 85, 14],
];
const level = (n) => (n >= 60 ? 'red' : n >= 45 ? 'yellow' : 'green');
const athletes = SQUAD.map(([name], id) => ({ id, name, sport: 'Skating' }));
const checkins = SQUAD.filter((a) => a[1]).map(([athlete_name, [energy, sleep, soreness, mood]]) => ({ athlete_name, energy, sleep, soreness, mood }));
const insights = Object.fromEntries(SQUAD.map(([name, , ready]) => [name, { score: ready }]));
const risks = Object.fromEntries(SQUAD.map(([name, , , n]) => [name, { risk_level: level(n), injury_risk_score: n }]));

/**
 * The coach's own dashboard, running on a made-up squad. The filters work; the
 * links to an athlete do not, because there is nobody behind them.
 */
export default function Preview() {
    const box = useRef(null);
    useEffect(() => {
        const calm = () => box.current?.querySelectorAll('a').forEach((a) => { a.tabIndex = -1; });
        calm();
        const seen = new MutationObserver(calm);
        seen.observe(box.current, { childList: true, subtree: true });
        return () => seen.disconnect();
    }, []);
    return (
        <figure className="landing-preview">
            <div ref={box} onClickCapture={(e) => { if (e.target.closest('a')) e.preventDefault(); }}
                className="relative rounded-2xl sm:rounded-3xl border border-white/10 bg-gray-900 text-white p-4 sm:p-6 lg:p-8 max-h-[640px] sm:max-h-none overflow-hidden text-left">
                <div className="flex items-baseline justify-between gap-4 mb-5">
                    <p className="text-2xl sm:text-3xl font-black tracking-tight">Today</p>
                    <p className="text-gray-400 text-sm">Example squad, made-up names</p>
                </div>
                <Overview athletes={athletes} checkins={checkins} insights={insights} risks={risks} attendance={{}} />
                <div className="sm:hidden absolute inset-x-0 bottom-0 h-32 bg-gradient-to-t from-gray-900 to-transparent pointer-events-none" />
            </div>
        </figure>
    );
}
