import React from 'react';
import { useInView, prefersStill } from './useInView';
import CountUp from './CountUp';

/** A readiness ring that fills to `value` (of 100) when it is first seen. */
export default function ReadinessRing({ value = 72, size = 168 }) {
    const [ref, seen] = useInView({ edge: 0.1 });
    const r = 70;
    const c = 2 * Math.PI * r;
    const arc = c * 0.75; // a three-quarter dial, open at the bottom
    const fill = arc * (value / 100);
    const still = prefersStill();
    return (
        <div ref={ref} className="relative" style={{ width: size, height: size }}>
            <svg viewBox="0 0 168 168" width={size} height={size} style={{ transform: 'rotate(135deg)' }}>
                <defs>
                    <linearGradient id="ringGrad" x1="0" y1="0" x2="1" y2="1">
                        <stop offset="0%" stopColor="#4ade80" />
                        <stop offset="100%" stopColor="#22c55e" />
                    </linearGradient>
                </defs>
                <circle cx="84" cy="84" r={r} fill="none" stroke="rgba(255,255,255,0.07)" strokeWidth="10" strokeLinecap="round" strokeDasharray={`${arc} ${c}`} />
                <circle
                    cx="84" cy="84" r={r} fill="none" stroke="url(#ringGrad)" strokeWidth="10" strokeLinecap="round"
                    strokeDasharray={`${seen || still ? fill : 0} ${c}`}
                    style={{ transition: still ? 'none' : 'stroke-dasharray 1.6s cubic-bezier(.2,.8,.2,1) .15s', filter: 'drop-shadow(0 0 8px rgba(74,222,128,.35))' }}
                />
            </svg>
            <div className="absolute inset-0 flex flex-col items-center justify-center">
                <span className="display text-6xl text-green-400 leading-none tracking-wider"><CountUp value={value} /></span>
                <span className="text-[10px] uppercase tracking-[0.12em] text-gray-500 font-bold mt-1">Ready to train</span>
            </div>
        </div>
    );
}
