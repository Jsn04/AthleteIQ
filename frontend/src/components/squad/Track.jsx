import React, { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { LEVEL_FILL } from '../common/risk';
import { prefersStill } from '../motion/useInView';
import { ZONES, pack, shortNames } from './standing';

const ROW = 46;
const INK = { red: 'text-rose-300', yellow: 'text-amber-300', green: 'text-emerald-300' };

export const Alert = ({ level, className = '' }) => (
    <svg viewBox="0 0 16 16" width="15" height="15" className={`shrink-0 ${className}`} aria-hidden="true">
        <path d="M8 1.6 15 14H1z" fill={LEVEL_FILL[level]} /><path d="M8 6v3.6M8 11.6v.2" stroke="rgb(var(--paper))" strokeWidth="1.7" strokeLinecap="round" />
    </svg>
);

/** One athlete. Comes in from the start line the first time their score is known. */
function Tag({ p, name, on, spot, onPick }) {
    const [out, setOut] = useState(prefersStill());
    useEffect(() => {
        if (out) return undefined;
        const t = setTimeout(() => setOut(true), 60);
        return () => clearTimeout(t);
    }, [out]);
    const hurt = p.injury === 'red' || p.injury === 'yellow';
    return (
        <button type="button" onClick={() => onPick(p.athlete.id)} aria-pressed={on}
            aria-label={`${p.athlete.name}, ready to train ${p.ready}${p.row ? '' : ', no check-in yet'}${hurt ? `, injury risk ${p.danger}` : ''}`}
            className={`h-9 flex items-center justify-center gap-1.5 rounded-full border px-3 text-sm font-semibold whitespace-nowrap transition-colors ${spot ? 'absolute left-0 bottom-0' : ''} ${on
                ? 'z-10 bg-indigo-600 border-indigo-400 text-white' : p.row
                    ? 'bg-gray-800 border-gray-600 text-gray-100 hover:border-gray-300' : 'bg-gray-900 border-dashed border-gray-500 text-gray-300 hover:border-gray-300'}`}
            style={spot && {
                width: spot.w, transform: `translate(${out ? spot.x : 0}px, ${-spot.row * ROW}px)`, opacity: out ? 1 : 0,
                transition: prefersStill() ? 'none' : `transform .9s cubic-bezier(.16,1,.3,1) ${Math.round(spot.x / 4)}ms, opacity .25s, background-color .15s, border-color .15s`,
            }}>
            <span className="truncate">{name}</span>
            <span className={`tabular-nums font-bold ${on ? 'text-white' : 'text-gray-300'}`}>{p.ready}</span>
            {hurt && <Alert level={p.injury} />}
        </button>
    );
}

/**
 * The squad along one line, from rest to ready. Each part is what those
 * athletes should do today. On a phone the three parts are stacked instead.
 */
export default function Track({ people, picked, onPick, reading, wideFrom = 760 }) {
    const box = useRef(null);
    const [width, setWidth] = useState(0);
    useLayoutEffect(() => {
        const read = () => setWidth(box.current?.clientWidth || 0);
        read();
        if (!window.ResizeObserver) return undefined;
        const seen = new ResizeObserver(read);
        seen.observe(box.current);
        return () => seen.disconnect();
    }, []);

    const names = shortNames(people.map((p) => p.athlete.name));
    const of = (key) => people.filter((p) => p.spot.zone === key);
    const wide = width >= wideFrom;
    const tagWidth = (p) => Math.min(150, 52 + names[p.athlete.name].length * 8.2 + (['red', 'yellow'].includes(p.injury) ? 21 : 0));
    const { spots, rows } = wide ? pack(people.map((p) => ({ id: p.athlete.id, zone: p.spot.zone, at: p.spot.at, w: tagWidth(p) })), width) : { spots: {}, rows: 0 };
    const head = (z) => (
        <p className={`flex items-baseline gap-2 font-bold ${INK[z.key]}`}>{z.label}<span className="tabular-nums text-gray-100">{reading ? '' : of(z.key).length}</span></p>
    );

    return (
        <div ref={box} role="group" aria-label="The squad from rest to ready">
            {wide ? (
                <div className="relative rounded-xl overflow-hidden bg-gray-900" style={{ height: 78 + Math.max(3, rows) * ROW }}>
                    <div className="absolute inset-0 flex" aria-hidden="true">
                        {ZONES.map((z) => <span key={z.key} className="border-r border-gray-700/70 last:border-0 flex items-end" style={{ width: `${z.share * 100}%` }}><span className="w-full h-1" style={{ background: LEVEL_FILL[z.key] }} /></span>)}
                    </div>
                    <div className="absolute inset-x-0 top-0 flex">
                        {ZONES.map((z) => <div key={z.key} className="px-4 pt-3.5" style={{ width: `${z.share * 100}%` }}>{head(z)}</div>)}
                    </div>
                    <div className="absolute inset-x-0" style={{ bottom: 18 }}>
                        {people.map((p) => <Tag key={p.athlete.id} p={p} name={names[p.athlete.name]} on={picked === p.athlete.id} onPick={onPick} spot={{ ...spots[p.athlete.id], w: tagWidth(p) }} />)}
                    </div>
                </div>
            ) : width > 0 && (
                <div className="rounded-xl overflow-hidden bg-gray-900 divide-y divide-gray-700/70">
                    {ZONES.map((z) => (
                        <div key={z.key} className="px-3.5 py-3.5">
                            {head(z)}
                            {of(z.key).length > 0 && (
                                <div className="flex flex-wrap gap-2 mt-2.5">
                                    {[...of(z.key)].sort((a, b) => a.ready - b.ready).map((p) => <Tag key={p.athlete.id} p={p} name={names[p.athlete.name]} on={picked === p.athlete.id} onPick={onPick} />)}
                                </div>
                            )}
                        </div>
                    ))}
                </div>
            )}
        </div>
    );
}
