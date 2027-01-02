import React, { useState } from 'react';
import { METRICS, wordFor } from '../checkin/metrics';

const DAYS = 14;
const dayOf = (iso) => new Date(iso).toLocaleDateString('en-IN', { weekday: 'short', day: 'numeric', month: 'short' });
const isToday = (iso) => new Date(iso).toDateString() === new Date().toDateString();

/**
 * The last check-ins, one column each, with the four answers on top of one
 * another. Touch a column to read that day. `history` is newest first.
 */
export default function Answers({ history, child = '' }) {
    const [hover, setHover] = useState(null);
    const [kept, setKept] = useState(null);
    const shown = history.slice(0, DAYS).reverse();
    const last = shown.length - 1;
    const at = hover ?? (kept != null && kept <= last ? kept : last);
    const day = shown[at];
    if (!day) return null;
    const week = history.slice(0, 7);
    const usually = (k) => { const v = week.map((h) => h[k]).filter((n) => n != null); return v.length > 2 ? (v.reduce((a, b) => a + b, 0) / v.length).toFixed(1) : null; };
    return (
        <section aria-labelledby="felt">
            <div className="flex items-baseline justify-between gap-4 mb-6">
                <h2 id="felt" className="t-sub">{child ? `How ${child} has felt` : "How you've felt"}</h2>
                <p className="text-soft t-body" aria-live="polite">{isToday(day.created_at) ? 'Today' : dayOf(day.created_at)}</p>
            </div>
            <div className="grid grid-cols-[72px_minmax(0,1fr)_52px] sm:grid-cols-[120px_minmax(0,1fr)_190px] gap-x-4 sm:gap-x-6">
                <div>{METRICS.map((m) => <div key={m.key} className="h-[68px] flex flex-col justify-end pb-1 border-b border-line"><span className="t-label font-semibold">{m.label}</span>{m.highIsBad && <span className="t-label text-soft">low is good</span>}</div>)}</div>
                <div className="flex" role="group" aria-label={child ? 'Check-ins' : 'Your check-ins'} onPointerLeave={() => setHover(null)}>
                    {shown.map((h, i) => (
                        <button key={h.id || h.created_at} type="button" aria-pressed={at === i} onClick={() => setKept(i)} onPointerEnter={(e) => e.pointerType === 'mouse' && setHover(i)}
                            aria-label={`${dayOf(h.created_at)}: ${METRICS.map((m) => `${m.label} ${h[m.key]}`).join(', ')}`}
                            className={`flex-1 min-w-0 rounded-t-xl transition-colors ${at === i ? 'bg-line/60' : ''}`}>
                            {METRICS.map((m, k) => (
                                <span key={m.key} className="h-[68px] flex items-end px-[2px] sm:px-1 pt-4 border-b border-line">
                                    <span className={`bar-rise block w-full rounded-t-sm transition-colors ${at === i ? 'bg-ink' : 'bg-edge'}`} style={{ height: `${Math.max(4, (h[m.key] || 0) * 10)}%`, animationDelay: `${i * 30 + k * 60}ms` }} />
                                </span>
                            ))}
                        </button>
                    ))}
                </div>
                <div>{METRICS.map((m) => (
                    <div key={m.key} className="h-[68px] flex items-end sm:items-center gap-4 pb-1 sm:pb-0 sm:pt-4 border-b border-line">
                        <span className="t-sub tabular-nums w-8">{day[m.key] ?? '–'}</span>
                        <span className="hidden sm:block t-label leading-tight"><span className="block">{day[m.key] ? wordFor(m, day[m.key]) : ''}</span>{usually(m.key) && <span className="text-soft">usually {usually(m.key)}</span>}</span>
                    </div>
                ))}</div>
            </div>
            {day.notes && <p className="text-soft mt-4 max-w-[40rem]">{child || 'You'} wrote: “{day.notes}”</p>}
        </section>
    );
}
