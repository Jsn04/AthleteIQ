import React, { useCallback, useEffect, useState } from 'react';
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import api from '../../api';
import Chips from '../checkin/Chips';
import WhenSeen from '../motion/WhenSeen';
import { COLOURS, RATING, from, headline, shown } from './results';

const day = (iso, more) => new Date(`${iso}T00:00:00`).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', ...more });

const TONES = { green: '#34d399', yellow: '#fbbf24', red: '#fb7185', unknown: '#818cf8' };
const ARROWS = { better: '↗', worse: '↘', same: '→' };
const WAYS = { better: 'going up', worse: 'going down', same: 'steady' };

/** A tiny line. Up is always better. */
function Spark({ points, colour }) {
    if (points.length < 2) return null;
    const low = Math.min(...points);
    const gap = Math.max(...points) - low || 1;
    const at = points.map((p, i) => `${(i / (points.length - 1)) * 100},${26 - ((p - low) / gap) * 22}`).join(' ');
    return <svg viewBox="0 0 100 30" preserveAspectRatio="none" className="w-full h-8 mt-3" aria-hidden="true"><polyline points={at} fill="none" stroke={colour} strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" vectorEffect="non-scaling-stroke" /></svg>;
}

/** What results, the coach's notes and the check-ins say together. */
function Picture({ level, title, text, parts }) {
    return (
        <div className="rounded-2xl p-5 mb-6 border bg-gray-900/40" style={{ borderColor: `${TONES[level]}55` }}>
            <p className="text-xl font-black tracking-tight" style={{ color: TONES[level] }}>{title}</p>
            <p className="text-gray-200 text-sm mt-1.5 leading-relaxed max-w-2xl">{text}</p>
            <div className="grid sm:grid-cols-3 gap-3 mt-4">
                {parts.map((p) => (
                    <div key={p.key} className="bg-gray-800 rounded-xl p-4 border border-gray-700/70 flex flex-col">
                        <p className="flex justify-between text-xs font-bold text-gray-400"><span>{p.label}</span><span className="text-base leading-none" style={{ color: TONES[p.level] }} aria-label={WAYS[p.direction]}>{ARROWS[p.direction]}</span></p>
                        <p className="text-gray-100 text-sm mt-1.5 leading-snug flex-1">{p.text}</p>
                        <Spark points={p.points} colour={TONES[p.level]} />
                    </div>
                ))}
            </div>
        </div>
    );
}

/** Whether an athlete is getting better, from what the coach has logged. */
export default function Performance({ academyId, name, coach = false, className = '' }) {
    const [data, setData] = useState(undefined); // undefined while loading, null when it failed
    const [picked, setPicked] = useState('');

    const load = useCallback(async () => {
        try {
            const r = await api.get(`/performance/${encodeURIComponent(name)}`, { params: { academy_id: academyId, view: coach ? 'coach' : 'athlete' } });
            setData(r.data);
        } catch { setData((was) => was || null); }
    }, [academyId, name, coach]);
    useEffect(() => { setData(undefined); setPicked(''); load(); }, [load]);

    const results = data?.results || [];
    const weeks = data?.weeks || [];
    const trained = weeks.some((w) => w.sessions);
    if (data === undefined || (!coach && (!data || (!results.length && !trained && !data.picture)))) return null;

    // Something measured says more than an opinion, so it opens first.
    const r = results.find((x) => x.metric === picked) || results.find((x) => x.metric !== RATING) || results[0];
    const colour = r && COLOURS[r.direction];
    const most = Math.max(1, ...weeks.map((w) => w.sessions));
    return (
        <section className={`bg-gray-800 rounded-2xl p-5 sm:p-6 border border-gray-700 ${className}`} aria-label="Performance">
            <div className="flex justify-between items-start gap-4 flex-wrap mb-5">
                <div>
                    <h2 className="text-lg font-black text-white tracking-tight">Performance management</h2>
                    <p className="text-gray-500 text-xs mt-0.5">{coach ? 'From your session notes, results and their check-ins' : 'Your results and check-ins together'}</p>
                </div>
            </div>

            {!data && (
                <p className="text-gray-400 text-sm">Performance didn't load. <button type="button" onClick={load} className="text-indigo-400 hover:text-indigo-300 font-bold">Try again</button></p>
            )}
            {data?.picture && <Picture {...data.picture} />}

            {data && !r && !data.picture && (
                <p className="text-gray-400 text-sm leading-relaxed">Write a short note when you log a session. After a few, this shows whether they are improving.</p>
            )}
            {r && (
                <>
                    {results.length > 1 && <div className="mb-5"><Chips label="Result" options={results.map((x) => x.metric)} picked={[r.metric]} onToggle={setPicked} /></div>}
                    <div className="grid lg:grid-cols-3 gap-6 items-center">
                        <div>
                            <p className="text-3xl font-black tracking-tight" style={{ color: colour }}>
                                {r.direction === 'better' && <span aria-hidden="true">↑ </span>}{r.direction === 'worse' && <span aria-hidden="true">↓ </span>}{headline(r)}
                            </p>
                            <p className="text-gray-300 text-sm mt-1.5">{from(r)}</p>
                            {r.points.length > 1 && <p className="text-gray-500 text-xs mt-1">Since {day(r.points[0].date)}, over {r.points.length} {r.metric === RATING ? 'sessions' : 'results'}</p>}
                            <p className="text-gray-400 text-sm mt-4">Best <span className="text-white font-bold">{shown(r.best, r.unit)}</span></p>
                        </div>
                        <div className="lg:col-span-2">
                            {r.points.length > 1 && (
                                <WhenSeen height={210}>
                                    <ResponsiveContainer width="100%" height={210}>
                                        <AreaChart data={r.points} margin={{ top: 8, right: 8, left: 0, bottom: 0 }}>
                                            <defs>
                                                <linearGradient id="perf" x1="0" y1="0" x2="0" y2="1">
                                                    <stop offset="5%" stopColor={colour} stopOpacity={0.35} />
                                                    <stop offset="95%" stopColor={colour} stopOpacity={0} />
                                                </linearGradient>
                                            </defs>
                                            <CartesianGrid strokeDasharray="3 3" stroke="#374151" vertical={false} />
                                            <XAxis dataKey="date" tickFormatter={(d) => day(d)} tick={{ fill: '#9ca3af', fontSize: 10 }} axisLine={false} tickLine={false} minTickGap={28} />
                                            {/* Up is always better, so a time counts down. */}
                                            <YAxis reversed={r.lower_is_better} domain={r.unit === '/5' ? [1, 5] : [(low) => Math.floor(low - Math.abs(low) * 0.02), (high) => Math.ceil(high + Math.abs(high) * 0.02)]}
                                                ticks={r.unit === '/5' ? [1, 2, 3, 4, 5] : undefined} tickFormatter={(v) => (r.unit === 'sec' ? shown(v, 'sec').replace(' sec', '') : Number(v.toFixed(1)))}
                                                tick={{ fill: '#9ca3af', fontSize: 10 }} axisLine={false} tickLine={false} width={44} />
                                            <Tooltip labelFormatter={(d) => day(d, { weekday: 'short' })} formatter={(v) => [shown(v, r.unit), r.metric]}
                                                contentStyle={{ backgroundColor: '#1f2937', border: '1px solid #374151', borderRadius: '12px' }} />
                                            <Area type="monotone" dataKey="value" baseValue={r.lower_is_better ? 'dataMax' : 'dataMin'} stroke={colour} strokeWidth={3} fill="url(#perf)" dot={r.points.length <= 16 ? { r: 3, fill: colour, strokeWidth: 0 } : false} />
                                        </AreaChart>
                                    </ResponsiveContainer>
                                </WhenSeen>
                            )}
                        </div>
                    </div>
                </>
            )}

            {trained && (
                <div className={r ? 'mt-6 pt-5 border-t border-gray-700/60' : 'mt-5'}>
                    <p className="text-gray-300 text-sm font-bold mb-3">Sessions each week</p>
                    <div className="flex items-end gap-2 h-20">
                        {weeks.map((w) => (
                            <div key={w.week} className="flex-1 flex flex-col items-center justify-end h-full min-w-0" title={`${w.sessions} sessions, ${w.minutes} minutes`}>
                                <span className="text-white text-xs font-bold mb-1">{w.sessions || ''}</span>
                                <div className="w-full rounded-t-md bg-indigo-500/70" style={{ height: `${Math.max(3, (w.sessions / most) * 52)}px`, opacity: w.sessions ? 1 : 0.25 }} />
                            </div>
                        ))}
                    </div>
                    <div className="flex justify-between text-gray-500 text-[11px] mt-1.5"><span>{day(weeks[0].week)}</span><span>This week</span></div>
                </div>
            )}
        </section>
    );
}
