import React, { useState } from 'react';
import { METRICS, wordFor } from '../../components/checkin/metrics';
import { LEVEL_TEXT } from '../../components/common/risk';
import { useInView } from '../../components/motion/useInView';
import Dial from './Dial';
import { DO, story, visitor } from './squad';

/** The score, moved by the visitor's own four answers. */
export default function Answer() {
    const [ref, seen] = useInView({ edge: 0.25 });
    const [a, setA] = useState({ energy: 7, sleep: 8, soreness: 4, mood: 7 });
    const you = visitor(a);
    return (
        <div ref={ref} className="grid lg:grid-cols-2 lg:grid-rows-[1fr_auto_auto_1fr] gap-x-20 gap-y-9 items-center rounded-3xl border border-white/10 bg-[#0d1322] p-6 sm:p-14">
            <div className="lg:row-start-2">
                <h2 className="display text-5xl sm:text-7xl tracking-wide text-white leading-[.94]">A clear answer<br />for every athlete.</h2>
                <p className="text-gray-300 text-lg leading-relaxed mt-5 max-w-[46ch]">Green means train as planned. Amber means go easier. Red means rest, and talk to them first. Move the answers and see.</p>
            </div>
            <div className="order-last lg:order-none lg:row-start-3 lg:col-start-1">
                <div className="space-y-4 max-w-[480px]">
                    {METRICS.map((m) => (
                        <label key={m.key} className="grid grid-cols-[84px_minmax(0,1fr)] sm:grid-cols-[84px_minmax(0,1fr)_132px] items-center gap-x-5">
                            <span className="font-semibold text-gray-100">{m.label}</span>
                            <input type="range" min="1" max="10" value={a[m.key]} onChange={(e) => setA({ ...a, [m.key]: Number(e.target.value) })} aria-valuetext={`${a[m.key]}, ${wordFor(m, a[m.key])}`} className="landing-range w-full" style={{ '--tone': m.track }} />
                            <span className="hidden sm:block text-sm text-gray-400">{wordFor(m, a[m.key])}</span>
                        </label>
                    ))}
                </div>
            </div>
            <div className="lg:col-start-2 lg:row-start-1 lg:row-span-4">
                <Dial value={you.ready} live={seen} />
                <p className="text-center leading-relaxed text-gray-300 max-w-[40ch] mx-auto min-h-[5rem] -mt-4" aria-live="polite"><span className={`block text-2xl font-bold ${LEVEL_TEXT[you.plan]}`}>{DO[you.plan]}</span>{story(you)}</p>
            </div>
        </div>
    );
}
