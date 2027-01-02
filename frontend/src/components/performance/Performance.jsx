import React, { useEffect, useState } from 'react';
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { useLive } from '../../data';
import Chips from '../checkin/Chips';
import WhenSeen from '../motion/WhenSeen';
import { COLOURS, RATING, from, headline, shown } from './results';

const day = (iso, more) => new Date(`${iso}T00:00:00`).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', ...more });

const TONES = { green: 'rgb(var(--go))', yellow: 'rgb(var(--easy))', red: 'rgb(var(--rest))', unknown: 'rgb(var(--ink))' };
const TURN = { better: -45, worse: 45, same: 0 };
const WAYS = { better: 'going up', worse: 'going down', same: 'steady' };

/** A tiny line. Up is always better. */
function Spark({ points, colour }) {
    if (points.length < 2) return null;
    const low = Math.min(...points);
    const gap = Math.max(...points) - low || 1;
    const at = points.map((p, i) => `${(i / (points.length - 1)) * 100},${26 - ((p - low) / gap) * 22}`).join(' ');
    return <svg viewBox="0 0 100 30" preserveAspectRatio="none" className="w-full h-8 mt-4" aria-hidden="true"><polyline points={at} fill="none" stroke={colour} strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" vectorEffect="non-scaling-stroke" /></svg>;
}

/** What results, the coach's notes and the check-ins say together. */
function Picture({ level, title, text, parts }) {
    return (
        <div className="mb-12">
            <p className="t-sub" style={{ color: TONES[level] }}>{title}</p>
            <p className="text-ink mt-2 max-w-[62ch]">{text}</p>
            <div className="grid sm:grid-cols-3 gap-x-12 gap-y-6 mt-6">
                {parts.map((p) => (
                    <div key={p.key}>
                        <p className="flex items-center justify-between font-semibold text-ink">{p.label}
                            <svg viewBox="0 0 20 20" width="18" height="18" fill="none" stroke={TONES[p.level]} strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label={WAYS[p.direction]} style={{ transform: `rotate(${TURN[p.direction] ?? 0}deg)` }}><path d="M3 10h14M11.5 4.5 17 10l-5.5 5.5" /></svg>
                        </p>
                        <p className="text-soft t-label mt-1">{p.text}</p>
                        <Spark points={p.points} colour={TONES[p.level]} />
                    </div>
                ))}
            </div>
        </div>
    );
}

/** Whether an athlete is getting better, from what the coach has logged. */
export default function Performance({ academyId, name, coach = false, plain = false, className = '' }) {
    const [picked, setPicked] = useState('');

    const live = useLive(name && `/performance/${encodeURIComponent(name)}`, { academy_id: academyId, view: coach ? 'coach' : 'athlete' }, { timeout: 30000 });
    const data = live.failed ? null : live.data; // undefined while loading, null when it failed
    const load = live.reload;
    useEffect(() => { setPicked(''); }, [name]);

    const results = data?.results || [];
    const weeks = data?.weeks || [];
    const trained = weeks.some((w) => w.sessions);
    if (data === undefined || (!coach && (!data || (!results.length && !trained && !data.picture)))) return null;

    // Something measured says more than an opinion, so it opens first.
    const r = results.find((x) => x.metric === picked) || results.find((x) => x.metric !== RATING) || results[0];
    const colour = r && COLOURS[r.direction];
    const most = Math.max(1, ...weeks.map((w) => w.sessions));
    return (
        <section className={`${plain ? '' : 'rounded-2xl p-4 sm:p-6 border border-line'} ${className}`} aria-label="Performance">
            <h2 className="t-sub mb-6">{coach ? 'Is the training working?' : 'Are you getting better?'}</h2>

            {!data && (
                <p className="text-soft t-label">Performance didn't load. <button type="button" onClick={load} className="text-ink hover:text-ink font-semibold">Try again</button></p>
            )}
            {/* The results have their own graph below. */}
            {data?.picture && <Picture {...data.picture} parts={data.picture.parts.filter((p) => p.key !== 'timing' || !r)} />}

            {data && !r && !data.picture && (
                <p className="text-soft t-label">Write a short note when you log a session. After a few, this shows whether they are improving.</p>
            )}
            {r && (
                <>
                    {results.length > 1 && <div className="mb-6"><Chips label="Result" options={results.map((x) => x.metric)} picked={[r.metric]} onToggle={setPicked} /></div>}
                    <div className="grid lg:grid-cols-3 gap-6 items-center">
                        <div>
                            <p className="t-sub" style={{ color: colour }}>
                                {r.direction === 'better' && <span aria-hidden="true">↑ </span>}{r.direction === 'worse' && <span aria-hidden="true">↓ </span>}{headline(r)}
                            </p>
                            <p className="text-soft t-label mt-2">{from(r)}</p>
                            {r.points.length > 1 && <p className="text-soft t-label mt-1">Since {day(r.points[0].date)}, over {r.points.length} {r.metric === RATING ? 'sessions' : 'results'}</p>}
                            <p className="text-soft t-label mt-4">Best <span className="text-ink font-semibold">{shown(r.best, r.unit)}</span></p>
                        </div>
                        <div className="lg:col-span-2">
                            {r.points.length > 1 && (
                                <WhenSeen height={210}>
                                    <ResponsiveContainer width="100%" height={210}>
                                        <AreaChart data={r.points} margin={{ top: 8, right: 8, left: 0, bottom: 0 }}>
                                            <CartesianGrid strokeDasharray="3 3" stroke="rgb(var(--line))" vertical={false} />
                                            <XAxis dataKey="date" tickFormatter={(d) => day(d)} tick={{ fill: 'rgb(var(--soft))', fontSize: 12 }} axisLine={false} tickLine={false} minTickGap={28} />
                                            {/* Up is always better, so a time counts down. */}
                                            <YAxis reversed={r.lower_is_better} domain={r.unit === '/5' ? [1, 5] : [(low) => Math.floor(low - Math.abs(low) * 0.02), (high) => Math.ceil(high + Math.abs(high) * 0.02)]}
                                                ticks={r.unit === '/5' ? [1, 2, 3, 4, 5] : undefined} tickFormatter={(v) => (r.unit === 'sec' ? shown(v, 'sec').replace(' sec', '') : Number(v.toFixed(1)))}
                                                tick={{ fill: 'rgb(var(--soft))', fontSize: 12 }} axisLine={false} tickLine={false} width={44} />
                                            <Tooltip labelFormatter={(d) => day(d, { weekday: 'short' })} formatter={(v) => [shown(v, r.unit), r.metric]}
                                                contentStyle={{ backgroundColor: 'rgb(var(--paper))', border: '1px solid rgb(var(--edge))', borderRadius: '12px' }} />
                                            <Area type="monotone" dataKey="value" baseValue={r.lower_is_better ? 'dataMax' : 'dataMin'} stroke={colour} strokeWidth={3} fill={colour} fillOpacity={0.14} dot={r.points.length <= 16 ? { r: 3, fill: colour, strokeWidth: 0 } : false} />
                                        </AreaChart>
                                    </ResponsiveContainer>
                                </WhenSeen>
                            )}
                        </div>
                    </div>
                </>
            )}

            {trained && (
                <div className={r ? 'mt-6 pt-6 border-t border-line' : 'mt-6'}>
                    <p className="text-soft t-label font-semibold mb-4">Sessions each week</p>
                    <div className="flex items-end gap-2 h-20">
                        {weeks.map((w) => (
                            <div key={w.week} className="flex-1 flex flex-col items-center justify-end h-full min-w-0" title={`${w.sessions} sessions, ${w.minutes} minutes`}>
                                <span className="text-ink t-label font-semibold mb-1">{w.sessions || ''}</span>
                                <div className="w-full rounded-t-md bg-soft" style={{ height: `${Math.max(3, (w.sessions / most) * 52)}px`, opacity: w.sessions ? 1 : 0.25 }} />
                            </div>
                        ))}
                    </div>
                    <div className="flex justify-between text-soft t-label mt-2"><span>{day(weeks[0].week)}</span><span>This week</span></div>
                </div>
            )}
        </section>
    );
}
