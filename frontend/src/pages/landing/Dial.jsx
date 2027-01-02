import React from 'react';
import useTween from '../../components/motion/useTween';
import { LEVEL_FILL, LEVEL_TEXT, readyLevel } from '../../components/common/risk';

const TICKS = 61;
const END = [[60, 'green'], [45, 'yellow'], [0, 'red']];
const at = (r, deg) => { const a = (deg * Math.PI) / 180; return [150 + r * Math.cos(a), 150 + r * Math.sin(a)]; };

/** The ready to train score on a stopwatch face: 0 to 100 around three quarters of a circle. */
export default function Dial({ value, live = true }) {
    const [now] = useTween([live ? value : 0], 900);
    const level = readyLevel(Math.round(now));
    return (
        <div className="relative w-full max-w-[420px] aspect-square mx-auto" role="img" aria-label={`Ready to train: ${value} out of 100`}>
            <svg viewBox="0 0 300 300" className="w-full h-full" aria-hidden="true">
                {Array.from({ length: TICKS }, (_, i) => {
                    const n = (i / (TICKS - 1)) * 100;
                    const long = i % 6 === 0;
                    const [x1, y1] = at(long ? 112 : 119, 135 + n * 2.7);
                    const [x2, y2] = at(138, 135 + n * 2.7);
                    return <line key={i} x1={x1} y1={y1} x2={x2} y2={y2} strokeWidth={long ? 4 : 2.6} strokeLinecap="round" stroke={n <= now ? LEVEL_FILL[END.find(([from]) => n >= from)[1]] : '#263049'} />;
                })}
                {(() => { const [x, y] = at(100, 135 + now * 2.7); return <circle cx={x} cy={y} r="4.5" fill="#fff" />; })()}
            </svg>
            <div className="absolute inset-0 flex flex-col items-center justify-center pt-2">
                <span className={`display text-[7.5rem] sm:text-[9rem] leading-[.8] tabular-nums ${LEVEL_TEXT[level]}`}>{Math.round(now)}</span>
                <span className="text-gray-300 font-semibold mt-4">Ready to train</span>
            </div>
        </div>
    );
}
