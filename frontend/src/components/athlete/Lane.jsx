import React from 'react';
import { useInView } from '../motion/useInView';

/** How far along a line of parts a value is, 0 to 1. Each part has `from`, `to` and its `share` of the line. */
export function along(parts, value) {
    let start = 0;
    for (let i = 0; i < parts.length; i += 1) {
        const p = parts[i];
        if (value < p.to || i === parts.length - 1) return start + Math.min(1, Math.max(0, (value - p.from) / (p.to - p.from))) * p.share;
        start += p.share;
    }
    return start;
}

/**
 * One number on a line that is split into what it means. The marker runs in
 * from the left the first time it is seen. `part` forces which part it is in.
 */
export default function Lane({ parts, value, part, tag, big = false, label }) {
    const [ref, seen] = useInView({ edge: 0.05 });
    const known = value != null;
    let at = known ? along(parts, value) : 0;
    const now = known ? parts.find((p) => p.key === part) || parts.find((p) => value < p.to) || parts[parts.length - 1] : null;
    if (now) {
        // A part that was chosen for another reason holds the marker at its edge.
        let start = 0;
        for (const p of parts) { if (p === now) break; start += p.share; }
        at = Math.min(start + now.share - 0.012, Math.max(start + 0.012, at));
    }
    return (
        <div ref={ref} role="img" aria-label={known ? `${label}: ${tag ?? value}, ${now.label}` : `${label}: not known yet`}>
            <div className={`relative ${big ? 'h-12' : 'h-9'}`}>
                {known && (
                    <span className={`absolute bottom-1.5 flex flex-col items-center font-bold tabular-nums text-white ${big ? 'text-base' : 'text-sm'}`}
                        style={{ left: `${(seen ? at : 0) * 100}%`, transform: `translateX(${at < 0.06 ? '-12%' : at > 0.94 ? '-88%' : '-50%'})`, opacity: seen ? 1 : 0, transition: 'left 1.1s cubic-bezier(.16,1,.3,1) .1s, opacity .25s' }}>
                        <span className={`rounded-full ${big ? 'bg-indigo-600 px-4 py-1.5' : 'bg-gray-700 px-3 py-1'}`}>{tag ?? value}</span>
                    </span>
                )}
            </div>
            <div className="flex gap-1">{parts.map((p) => <span key={p.key} className={`${big ? 'h-2.5' : 'h-2'} first:rounded-l-full last:rounded-r-full`} style={{ width: `${p.share * 100}%`, background: p.color, opacity: p === now ? 1 : 0.28, transition: 'opacity .3s' }} />)}</div>
            <div className="flex gap-1 mt-2.5">{parts.map((p) => <span key={p.key} className={`${big ? 'text-base' : 'text-sm'} ${p === now ? 'font-bold text-white' : 'text-gray-400'}`} style={{ width: `${p.share * 100}%` }}>{p.label}</span>)}</div>
        </div>
    );
}
