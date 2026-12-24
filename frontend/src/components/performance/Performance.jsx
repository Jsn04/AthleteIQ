import React, { useCallback, useEffect, useState } from 'react';
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import api from '../../api';
import Chips from '../checkin/Chips';
import WhenSeen from '../motion/WhenSeen';
import { Field } from '../profile/ProfileFields';
import { reason } from '../profile/profile';
import { COLOURS, RATING, UNITS, from, headline, parsed, shown } from './results';

const day = (iso, more) => new Date(`${iso}T00:00:00`).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', ...more });

function AddResult({ academyId, name, known, onDone, onCancel }) {
    const [metric, setMetric] = useState(known[0]?.metric || '');
    const [unit, setUnit] = useState(known[0]?.unit || 'sec');
    const [text, setText] = useState('');
    const [tried, setTried] = useState(false);
    const [error, setError] = useState('');
    const [busy, setBusy] = useState(false);
    const value = parsed(text, unit);

    const save = async (e) => {
        e.preventDefault();
        if (busy) return;
        if (!metric.trim() || value == null) { setTried(true); return; }
        setBusy(true);
        setError('');
        try {
            const { data } = await api.post('/performance', { athlete_name: name, metric: metric.trim(), value, unit }, { params: { academy_id: academyId }, timeout: 90000 });
            onDone(data);
        } catch (err) {
            setError(reason(err, "That didn't save. Check your connection and try again."));
            setBusy(false);
        }
    };

    return (
        <form onSubmit={save} noValidate className="drop-in bg-gray-900/50 border border-gray-700 rounded-2xl p-5 mb-6 space-y-4">
            <div className="grid sm:grid-cols-2 gap-4">
                <Field label="What was measured" placeholder="500 m, squat, long jump" maxLength={40} autoFocus list="measured" value={metric}
                    error={tried && !metric.trim() ? 'Say what was measured.' : ''}
                    onChange={(e) => {
                        setMetric(e.target.value);
                        const before = known.find((k) => k.metric.toLowerCase() === e.target.value.trim().toLowerCase());
                        if (before) setUnit(before.unit);
                    }} />
                <Field label="Result" inputMode="text" placeholder={unit === 'sec' ? '48.2 or 1:05.3' : '40'} value={text}
                    error={tried && value == null ? 'Enter a number.' : ''} onChange={(e) => setText(e.target.value)} />
            </div>
            <datalist id="measured">{known.map((k) => <option key={k.metric} value={k.metric} />)}</datalist>
            <Chips label="Unit" options={UNITS.map((u) => u.label)} picked={[UNITS.find((u) => u.key === unit)?.label]}
                onToggle={(l) => setUnit(UNITS.find((u) => u.label === l).key)} />
            {error && <p role="alert" className="bg-rose-500/10 border border-rose-500/30 text-rose-300 text-sm rounded-xl px-4 py-3">{error}</p>}
            <div className="flex gap-3">
                <button type="button" disabled={busy} onClick={onCancel} className="border border-gray-600 text-gray-200 hover:border-gray-400 px-4 py-2.5 rounded-xl text-sm font-bold transition">Cancel</button>
                <button type="submit" disabled={busy} className="bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-700 disabled:text-gray-400 text-white px-6 py-2.5 rounded-xl text-sm font-black transition">{busy ? 'Saving...' : 'Save result'}</button>
            </div>
        </form>
    );
}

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
    const [adding, setAdding] = useState(false);
    const [saved, setSaved] = useState(null);

    const load = useCallback(async () => {
        try {
            const r = await api.get(`/performance/${encodeURIComponent(name)}`, { params: { academy_id: academyId, view: coach ? 'coach' : 'athlete' } });
            setData(r.data);
        } catch { setData((was) => was || null); }
    }, [academyId, name, coach]);
    useEffect(() => { setData(undefined); setPicked(''); setSaved(null); load(); }, [load]);

    const results = data?.results || [];
    const weeks = data?.weeks || [];
    const trained = weeks.some((w) => w.sessions);
    if (data === undefined || (!coach && (!data || (!results.length && !trained && !data.picture)))) return null;

    // Something measured says more than an opinion, so it opens first.
    const r = results.find((x) => x.metric === picked) || results.find((x) => x.metric !== RATING) || results[0];
    const colour = r && COLOURS[r.direction];
    const most = Math.max(1, ...weeks.map((w) => w.sessions));
    const undo = async () => {
        try { await api.delete(`/performance/${saved.id}`, { params: { academy_id: academyId } }); setSaved(null); load(); } catch { /* it stays, and can be tried again */ }
    };

    return (
        <section className={`bg-gray-800 rounded-2xl p-5 sm:p-6 border border-gray-700 ${className}`} aria-label="Performance">
            <div className="flex justify-between items-start gap-4 flex-wrap mb-5">
                <div>
                    <h2 className="text-lg font-black text-white tracking-tight">Performance management</h2>
                    <p className="text-gray-500 text-xs mt-0.5">{coach ? "Results, your notes and their check-ins together" : 'Your results and check-ins together'}</p>
                </div>
                {coach && data && !adding && (
                    <button type="button" onClick={() => { setAdding(true); setSaved(null); }} className="bg-indigo-600 hover:bg-indigo-500 text-white px-4 py-2 rounded-xl text-sm font-bold transition">+ Add result</button>
                )}
            </div>

            {!data && (
                <p className="text-gray-400 text-sm">Performance didn't load. <button type="button" onClick={load} className="text-indigo-400 hover:text-indigo-300 font-bold">Try again</button></p>
            )}
            {adding && (
                <AddResult academyId={academyId} name={name} known={results.filter((x) => x.metric !== RATING)} onCancel={() => setAdding(false)}
                    onDone={(row) => { setAdding(false); setSaved(row); setPicked(results.find((x) => x.metric.toLowerCase() === row.metric.toLowerCase())?.metric || row.metric); load(); }} />
            )}
            {saved && (
                <p role="status" className="drop-in text-gray-300 text-sm mb-5">Saved {shown(Number(saved.value), saved.unit)} for {saved.metric}. <button type="button" onClick={undo} className="text-indigo-400 hover:text-indigo-300 font-bold">Undo</button></p>
            )}

            {data?.picture && <Picture {...data.picture} />}

            {data && !r && (
                <p className="text-gray-400 text-sm leading-relaxed">No results yet. Rate how they trained when you log a session, or add a time, weight or distance, and the change shows here.</p>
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
