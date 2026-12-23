import React from 'react';
import { wordFor, compare, usual, TONE } from './metrics';

/** The last seven check-ins as small bars, oldest first, with today's last. */
const Week = ({ metric, before, value }) => {
    const past = before.slice(0, 6).map((h) => h[metric.key]).filter((v) => v != null).reverse();
    const bars = [...past, value];
    return (
        <div className="flex items-end gap-1 h-8" role="img" aria-label={`Your last ${bars.length} ratings: ${bars.join(', ')}`}>
            {bars.map((v, i) => (
                <span key={`${bars.length}-${i}`} className="w-2.5 rounded-sm transition-all duration-300"
                    style={{ height: `${v * 10}%`, background: metric.track, opacity: i === bars.length - 1 ? 1 : 0.35 }} />
            ))}
        </div>
    );
};

/**
 * One rating. It starts empty: a slider that begins at 5 gets sent as 5 by
 * anyone in a hurry. Earlier answers only appear once this one is given, so
 * they inform the athlete without steering the answer.
 */
export default function RatingCard({ metric, value, before, onRate, children }) {
    const rated = value != null;
    const at = rated ? value : 5;
    const pct = ((at - 1) / 9) * 100;
    const versus = rated ? compare(metric, value, usual(before, metric.key)) : null;
    const rate = (e) => onRate(metric.key, parseInt(e.target.value, 10));

    return (
        <div className={`glow bg-gray-800 rounded-2xl p-4 sm:p-5 border transition-colors ${rated ? 'border-gray-600' : 'border-gray-700'}`}>
            <div className="flex items-start gap-3">
                <span className="w-10 h-10 rounded-xl flex items-center justify-center shrink-0" style={{ background: `${metric.track}1f` }}>
                    <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"
                        fill={metric.line ? 'none' : metric.track} stroke={metric.track}><path d={metric.icon} /></svg>
                </span>
                <div className="flex-1 min-w-0">
                    <h2 className="text-white font-black text-base leading-tight">{metric.label}</h2>
                    <p className="text-gray-400 text-xs mt-1 leading-snug sm:min-h-[2.75em]">{metric.ask}</p>
                </div>
                <p className={`font-black leading-none whitespace-nowrap ${rated ? `text-3xl ${metric.color}` : 'text-sm text-gray-500 pt-1'}`}>
                    {rated ? value : '– '}<span className="text-gray-500 text-sm font-bold">/10</span>
                </p>
            </div>

            <input type="range" min="1" max="10" value={at} onChange={rate}
                // Choosing the number the slider already rests on sends no change event.
                onPointerUp={rate} onKeyUp={(e) => { if (/^(Arrow|Home|End|Page|Enter| )/.test(e.key)) rate(e); }}
                aria-label={metric.ask} aria-valuetext={rated ? `${value} out of 10, ${wordFor(metric, value)}` : 'Not rated yet'}
                className={`aiq-slider mt-5 ${rated ? '' : 'unrated'}`}
                style={{ '--c': metric.track, background: rated ? `linear-gradient(to right, ${metric.track} ${pct}%, #374151 ${pct}%)` : '#374151' }} />
            <div className="flex justify-between text-[11px] font-bold text-gray-400 mt-2.5">
                <span>1 · {metric.low}</span><span>{metric.high} · 10</span>
            </div>

            <div className="mt-4 pt-3 border-t border-gray-700/70 min-h-[60px] flex items-center justify-between gap-3">
                {rated ? (
                    <>
                        <div className="min-w-0">
                            <p className="text-white text-sm font-bold">{wordFor(metric, value)}</p>
                            <p className={`text-xs font-bold mt-0.5 ${versus ? TONE[versus.tone] : 'text-gray-400'}`}>
                                {versus ? versus.text : 'Your usual shows after 3 check-ins'}
                            </p>
                        </div>
                        {before.length > 0 && <Week metric={metric} before={before} value={value} />}
                    </>
                ) : <p className="text-gray-400 text-xs leading-relaxed">{metric.why}</p>}
            </div>
            {children}
        </div>
    );
}
