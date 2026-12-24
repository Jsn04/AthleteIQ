import React, { useCallback, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import api from '../../api';
import { norm } from '../squad/squad';
import SquadResults from './SquadResults';

const GROUPS = [
    ['slipping', 'Slipping', 'Results are dropping', '#fb7185'],
    ['improving', 'Improving', 'Biggest gains first', '#34d399'],
    ['steady', 'Steady', 'About the same as before', '#818cf8'],
];
const TONES = { green: '#34d399', yellow: '#fbbf24', red: '#fb7185', unknown: '#9ca3af' };

function Line({ points, colour }) {
    if (points.length < 2) return null;
    const low = Math.min(...points);
    const gap = Math.max(...points) - low || 1;
    const at = points.map((p, i) => `${2 + (i / (points.length - 1)) * 86},${28 - ((p - low) / gap) * 24}`).join(' ');
    return <svg viewBox="0 0 90 32" className="w-24 h-9 shrink-0 hidden sm:block" aria-hidden="true"><polyline points={at} fill="none" stroke={colour} strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" /></svg>;
}

/** Whether the training is working, for the whole team. Each athlete's detail stays on their own page. */
export default function TeamPerformance({ academyId, sport }) {
    const [data, setData] = useState(undefined); // undefined while loading, null when it failed
    const [timing, setTiming] = useState(null); // open for this athlete, or '' for nobody in particular
    const [saved, setSaved] = useState('');

    const load = useCallback(async () => {
        try { setData((await api.get('/performance', { params: { academy_id: academyId }, timeout: 60000 })).data); } catch { setData((was) => was || null); }
    }, [academyId]);
    useEffect(() => { load(); }, [load]);

    const team = (data?.team || []).filter((t) => !sport || norm(t.sport) === norm(sport));
    const of = (group) => team.filter((t) => t.group === group);
    const none = of('none');
    const button = (label, onClick, main) => (
        <button type="button" onClick={onClick} className={`px-5 py-2.5 rounded-xl text-sm font-bold transition shrink-0 ${main ? 'bg-indigo-600 hover:bg-indigo-500 text-white' : 'border border-gray-600 text-gray-200 hover:border-gray-400'}`}>{label}</button>
    );

    return (
        <div>
            <div className="flex justify-between items-start gap-4 flex-wrap mb-6">
                <div>
                    <h2 className="text-2xl sm:text-3xl font-black tracking-tight">Performance Management</h2>
                    <p className="text-gray-400 text-sm mt-1">Is the training working? From results, your notes and their check-ins.</p>
                </div>
                {team.length > 0 && button('⏱ Time the squad', () => setTiming(''), true)}
            </div>
            {saved && <p role="status" className="drop-in bg-emerald-500/10 border border-emerald-500/30 text-emerald-300 text-sm font-bold rounded-xl px-4 py-3 mb-5">{saved}</p>}

            {data === undefined && <p className="text-gray-400 text-sm bg-gray-800 border border-gray-700 rounded-2xl p-8">Reading the team's results.</p>}
            {data === null && (
                <div className="bg-gray-800 border border-gray-700 rounded-2xl p-8 text-center">
                    <p className="text-gray-300 mb-4">Performance didn't load.</p>{button('Try again', () => { setData(undefined); load(); }, true)}
                </div>
            )}
            {data && !team.length && <p className="text-gray-400 bg-gray-800 border border-gray-700 rounded-2xl p-8">Add athletes to see how they are doing.</p>}

            {team.length > 0 && (
                <>
                    <div className="grid grid-cols-3 gap-3 mb-6">
                        {['improving', 'steady', 'slipping'].map((key) => {
                            const [, label, , colour] = GROUPS.find(([k]) => k === key);
                            return (
                                <div key={key} className="bg-gray-800 border border-gray-700 rounded-2xl px-3 py-5 text-center">
                                    <p className="text-4xl sm:text-5xl font-black" style={{ color: colour }}>{of(key).length}</p>
                                    <p className="text-gray-300 text-sm mt-1">{label}</p>
                                </div>
                            );
                        })}
                    </div>
                    {none.length === team.length && (
                        <p className="text-gray-300 text-sm leading-relaxed bg-indigo-500/10 border border-indigo-500/30 rounded-2xl p-5 mb-6">Time the squad today, and again in a week or two. This page then shows who is getting faster and who needs help.</p>
                    )}
                    {GROUPS.filter(([key]) => of(key).length).map(([key, label, note, colour]) => (
                        <section key={key} className="bg-gray-800 border border-gray-700 rounded-2xl p-5 sm:p-6 mb-5" aria-label={label}>
                            <div className="flex items-baseline justify-between gap-3 mb-2"><h3 className="text-lg font-black" style={{ color: colour }}>{label}</h3><p className="text-gray-400 text-xs">{note}</p></div>
                            <ul className="divide-y divide-gray-700/60">
                                {of(key).map((t) => (
                                    <li key={t.id}>
                                        <Link to={`/athlete/${encodeURIComponent(t.name)}`} className="flex items-center gap-4 py-3.5 group">
                                            <span className="w-11 h-11 rounded-full border-[3px] flex items-center justify-center font-black shrink-0 bg-gray-900" style={{ borderColor: colour }}>{t.name[0]}</span>
                                            <span className="min-w-0 flex-1">
                                                <span className="flex items-center gap-2 flex-wrap"><span className="font-black text-white group-hover:text-indigo-300 transition">{t.name}</span>
                                                    <span className="text-xs font-bold px-2.5 py-0.5 rounded-full border" style={{ color: TONES[t.level], borderColor: `${TONES[t.level]}55`, background: `${TONES[t.level]}18` }}>{t.title}</span></span>
                                                <span className="block text-gray-100 text-sm font-semibold mt-1">{t.headline}</span>
                                                <span className="block text-gray-400 text-sm mt-0.5 leading-relaxed">{t.text}</span>
                                            </span>
                                            <Line points={t.points} colour={colour} />
                                            <span className="text-gray-500 text-lg" aria-hidden="true">›</span>
                                        </Link>
                                    </li>
                                ))}
                            </ul>
                        </section>
                    ))}
                    {none.length > 0 && (
                        <section className="bg-gray-800 border border-gray-700 rounded-2xl p-5 sm:p-6" aria-label="Not enough results yet">
                            <h3 className="text-lg font-black text-white">Not enough results yet</h3>
                            <p className="text-gray-400 text-sm mt-1 mb-4">Two results of the same kind show a change.</p>
                            <ul className="grid sm:grid-cols-2 xl:grid-cols-3 gap-2.5">
                                {none.map((t) => (
                                    <li key={t.id} className="flex items-center gap-3 bg-gray-900/50 border border-gray-700/60 rounded-xl px-3.5 py-2.5">
                                        <Link to={`/athlete/${encodeURIComponent(t.name)}`} className="min-w-0 flex-1"><span className="block text-white text-sm font-bold truncate hover:text-indigo-300">{t.name}</span><span className="block text-gray-500 text-xs">{t.results ? `${t.results} so far` : 'None yet'}</span></Link>
                                        <button type="button" onClick={() => setTiming(t.id)} aria-label={`Add a result for ${t.name}`} className="text-indigo-400 hover:text-indigo-300 text-sm font-bold">Add</button>
                                    </li>
                                ))}
                            </ul>
                        </section>
                    )}
                </>
            )}
            {timing !== null && (
                <SquadResults academyId={academyId} team={team} measured={data.measured} first={timing} onClose={() => setTiming(null)}
                    onSaved={(n, metric) => { setTiming(null); setSaved(`Saved ${metric} for ${n} ${n === 1 ? 'person' : 'people'}.`); load(); }} />
            )}
        </div>
    );
}
