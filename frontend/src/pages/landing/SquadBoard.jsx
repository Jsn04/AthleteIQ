import React, { useState } from 'react';
import { LEVEL_FILL } from '../../components/common/risk';
import SportIcon from './SportIcon';
import { DO, SQUAD, story } from './squad';

const SHOWN = [0, 1, 3, 5, 2, 4].map((i) => SQUAD[i]);

/** This morning's squad, as a coach reads it. Pick somebody to see why. */
export default function SquadBoard() {
    const [at, setAt] = useState(0);
    return (
        <section aria-label="An example squad" className="rounded-xl border border-white/10 bg-[#0d1322]">
            <header className="flex items-center justify-between px-5 sm:px-6 py-3.5 border-b border-white/10">
                <h2 className="font-bold text-gray-100">Before training, {new Date().toLocaleDateString('en-IN', { weekday: 'long' })}</h2>
                <p className="text-sm text-gray-400">Example squad</p>
            </header>
            <ul>
                {SHOWN.map((p, i) => (
                    <li key={p.athlete.id} className="border-b border-white/[0.06] last:border-0">
                        <button type="button" aria-expanded={at === i} onClick={() => setAt(i)}
                            className={`w-full grid grid-cols-[24px_minmax(0,1fr)_30px_76px] sm:grid-cols-[24px_150px_minmax(0,1fr)_34px_84px] items-center gap-x-3 sm:gap-x-4 px-5 sm:px-6 py-3 text-left transition-colors ${at === i ? 'bg-white/[0.05]' : 'hover:bg-white/[0.03]'}`}>
                            <SportIcon sport={p.athlete.sport} size={22} className="text-gray-400" />
                            <span className="font-semibold text-gray-100 truncate">{p.athlete.name}</span>
                            <span className="hidden sm:block h-2 rounded-sm bg-white/[0.07]"><span className="bar-grow block h-full rounded-sm" style={{ width: `${p.ready}%`, background: LEVEL_FILL[p.plan], animationDelay: `${300 + i * 90}ms` }} /></span>
                            <span className="text-right font-bold tabular-nums text-gray-100">{p.ready}</span>
                            <span className="text-sm font-semibold" style={{ color: LEVEL_FILL[p.plan] }}>{DO[p.plan]}</span>
                        </button>
                        {at === i && <p className="drop-in bg-white/[0.05] pl-[3.6rem] sm:pl-16 pr-6 pb-3.5 text-[15px] leading-relaxed text-gray-300">{story(p)}</p>}
                    </li>
                ))}
            </ul>
        </section>
    );
}
