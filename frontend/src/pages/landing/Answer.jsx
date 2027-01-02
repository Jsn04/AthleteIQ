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
        <div ref={ref} className="cols-in lg:grid-rows-[1fr_auto_auto_1fr] gap-y-12 items-center rounded-3xl ring-1 ring-white/10 bg-[#0d1322] py-12">
            <div className="px-6 md:px-0 md:col-start-2 md:col-span-10 lg:col-start-2 lg:col-span-5 lg:row-start-2">
                <h2 className="display text-5xl sm:text-7xl tracking-wide text-white leading-[.94]">A clear answer<br />for every athlete.</h2>
                <p className="text-gray-300 text-lg leading-relaxed mt-6 max-w-[34rem]">Green means train as planned. Amber means go easier. Red means rest, and talk to them first. Move the answers and see.</p>
            </div>
            <div className="px-6 md:px-0 order-last lg:order-none md:col-start-2 md:col-span-10 lg:col-start-2 lg:col-span-5 lg:row-start-3">
                <div className="space-y-4">
                    {METRICS.map((m) => (
                        <label key={m.key} className="grid grid-cols-[84px_minmax(0,1fr)] sm:grid-cols-[84px_minmax(0,1fr)_132px] items-center gap-x-4">
                            <span className="font-semibold text-gray-100">{m.label}</span>
                            <input type="range" min="1" max="10" value={a[m.key]} onChange={(e) => setA({ ...a, [m.key]: Number(e.target.value) })} aria-valuetext={`${a[m.key]}, ${wordFor(m, a[m.key])}`} className="landing-range w-full" style={{ '--tone': m.track }} />
                            <span className="hidden sm:block text-sm text-gray-400">{wordFor(m, a[m.key])}</span>
                        </label>
                    ))}
                </div>
            </div>
            <div className="px-6 md:px-0 md:col-start-4 md:col-span-6 lg:col-start-8 lg:col-span-4 lg:row-start-1 lg:row-span-4">
                <Dial value={you.ready} live={seen} />
                <p className="text-center leading-relaxed text-gray-300 min-h-[5rem] -mt-4" aria-live="polite"><span className={`block text-2xl font-bold ${LEVEL_TEXT[you.plan]}`}>{DO[you.plan]}</span>{story(you)}</p>
            </div>
        </div>
    );
}
