import React, { useState } from 'react';
import useTween from '../../components/motion/useTween';
import SportIcon from './SportIcon';
import SCENES from './squad';

const TOP = 20;
const BASE = 200;

/** Pick a sport and see what its athletes follow week by week. */
export default function EverySport({ at, onSport }) {
    const { sport, result: { name, unit, values, low } } = SCENES[at];
    const [over, setOver] = useState(null);
    const min = Math.min(...values);
    const gap = Math.max(...values) - min;
    const ys = useTween(values.map((v) => { const k = (v - min) / gap; return Math.round(low ? TOP + k * 130 : 150 - k * 130); }), 800);
    const pts = ys.map((y, i) => [i * 200, y]);
    const i = over ?? 5;
    const u = unit === '%' ? '%' : unit && ` ${unit}`;
    const move = (e) => { const r = e.currentTarget.getBoundingClientRect(); setOver(Math.max(0, Math.min(5, Math.round(((e.clientX - r.left) / r.width) * 5)))); };
    const path = `M${pts.map((p) => p.join(' ')).join('L')}`;
    return (
        <>
            <div className="grid grid-cols-2 md:grid-cols-3 xl:grid-cols-6 gap-x-6 gap-y-4" role="group" aria-label="Pick your sport">
                {SCENES.map((s, k) => (
                    <button key={s.sport} type="button" aria-pressed={at === k} onClick={() => onSport(k)}
                        className={`flex items-center gap-1 sm:gap-2 rounded-full border px-2 sm:px-4 py-2 text-sm sm:text-base font-semibold whitespace-nowrap transition-colors ${at === k ? 'bg-indigo-600 border-indigo-600 text-white' : 'border-white/15 text-gray-300 hover:border-indigo-400 hover:text-white'}`}>
                        <SportIcon className="shrink-0" key={at === k ? 'on' : 'off'} draw={at === k} sport={s.sport} size={22} />{s.sport}
                    </button>
                ))}
            </div>
            <div className="mt-12">
                <p className="text-gray-300 text-lg min-h-[3.5rem]" aria-live="polite"><span key={sport} className="fade-in"><span className="font-semibold text-white">{name}</span>, week {i + 1}: <span className="font-semibold text-emerald-400 tabular-nums">{values[i]}{u}</span>{i > 0 && <span className="text-gray-400">, from {values[0]}{u} in week 1</span>}</span></p>
                <div className="relative h-52 mt-2 border-b border-white/15 touch-pan-y cursor-crosshair" onPointerMove={move} onPointerDown={move} onPointerLeave={() => setOver(null)}>
                    <svg viewBox={`0 0 1000 ${BASE}`} preserveAspectRatio="none" className="absolute inset-0 w-full h-full" role="img" aria-label={`${name} over six weeks: ${values.join(', ')}${u}`}>
                        <defs><linearGradient id="rise" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stopColor="#10b981" stopOpacity=".26" /><stop offset="1" stopColor="#10b981" stopOpacity="0" /></linearGradient></defs>
                        <path d={`${path}L1000 ${BASE}L0 ${BASE}Z`} fill="url(#rise)" />
                        <path d={path} fill="none" stroke="#34d399" strokeWidth="3" vectorEffect="non-scaling-stroke" strokeLinejoin="round" />
                    </svg>
                    <span className="absolute inset-y-0 w-px bg-white/25" style={{ left: `${i * 20}%`, transition: 'left .2s ease-out' }} />
                    <span className="absolute h-4 w-4 -ml-2 -mt-2 rounded-full bg-emerald-400 border-[3px] border-gray-950" style={{ left: `${i * 20}%`, top: `${(ys[i] / BASE) * 100}%`, transition: 'left .2s ease-out' }} />
                </div>
                <div className="flex justify-between text-sm text-gray-400 mt-2" aria-hidden="true"><span>Week 1</span><span>Week 6</span></div>
            </div>
        </>
    );
}
