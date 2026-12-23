import React, { useEffect, useState } from 'react';
import { prefersStill } from '../motion/useInView';

/* The small block skater from the front page's family, in AthleteIQ's colours.
   Drawn on a 14 x 24 grid: heights count up from the ground, x runs forwards
   from his middle, and he looks left, into the page. */
const C = {
    helmet: '#6366f1', deep: '#4338ca', stripe: '#ffffff', visor: '#0b1020', eye: '#ffffff',
    kit: '#e0e7ff', shade: '#a5b4fc', far: '#6b74a8', arm: '#ffffff',
    boot: '#eef2ff', bootShade: '#a5b4fc', sole: '#1e1b4b', wheel: '#818cf8',
};
const TICK = 170; // six small steps a second, like an old game

function cells({ wave, frame, blink }) {
    const out = [];
    const r = (x, y, w, h, c) => out.push([x, y, w, h, c]);
    const low = frame % 8 > 3 ? 1 : 0; // breathing
    const bodyY = 8 - low;
    const headY = 14 - low;
    const boot = (x) => {
        r(x - 2, 3, 3, 2, C.boot); r(x - 2, 2, 5, 1, C.boot); r(x - 2, 2, 1, 3, C.bootShade);
        r(x - 2, 1, 5, 1, C.sole);
        [-2, 0, 2].forEach((w) => r(x + w, 0, 1, 1, C.wheel));
    };
    const leg = (hip, x, c) => {
        const n = Math.max(1, bodyY - 5);
        const w = 3 + Math.max(0, Math.ceil(Math.abs(hip - x + 2) / n) - 1);
        for (let i = 0; i < n; i++) {
            const at = x - 2 + ((hip - x + 2) * (i + 0.5)) / n;
            r(Math.floor(at + 0.5) - (hip < x ? w - 3 : 0), 5 + i, w, 1, c);
        }
    };
    if (wave) {
        const s = frame % 2;
        r(4, bodyY + 3, 3, 2, C.shade); r(5 + s, bodyY + 5, 2, 4, C.shade); r(5 + s, bodyY + 9, 2, 1, C.boot);
    }
    leg(-4, -3, C.far); boot(-3);
    leg(0, 3, C.shade); boot(3);
    r(-4, bodyY, 8, 6, C.kit); r(-4, bodyY, 2, 6, C.shade);
    r(-5, headY, 10, 7, C.helmet); r(-4, headY + 7, 8, 1, C.helmet);
    r(-5, headY, 2, 7, C.deep); r(-4, headY + 7, 1, 1, C.deep);
    r(-3, headY + 5, 7, 1, C.stripe);
    r(0, headY + 1, 5, 4, C.visor);
    [1, 3].forEach((e) => r(e, headY + 2, 1, blink ? 1 : 2, C.eye));
    r(-1, bodyY + 1, 2, 4, C.arm);
    return out;
}

/**
 * Pacer himself. `alive` lets him breathe, blink, and wave on arriving and
 * every fifteen seconds; `greet` makes him wave now. `head` draws only his
 * head, for small badges.
 */
export default function PixelSkater({ block = 2, head = false, alive = false, greet = false }) {
    const [tick, setTick] = useState(0);
    useEffect(() => {
        if (!alive || prefersStill()) return undefined;
        const id = setInterval(() => { if (!document.hidden) setTick((t) => t + 1); }, TICK);
        return () => clearInterval(id);
    }, [alive]);

    const hello = tick % 90;
    const pose = {
        wave: !head && alive && (greet || (hello >= 3 && hello < 13)),
        frame: tick,
        blink: tick > 0 && tick % 19 === 0,
    };
    const high = head ? 9 : 24;
    return (
        <svg width={14 * block} height={high * block} viewBox={`0 0 14 ${high}`} shapeRendering="crispEdges" aria-hidden="true" className="block">
            {cells(pose).map(([x, y, w, h, c], i) => <rect key={i} x={7 - x - w} y={23 - y - h} width={w} height={h} fill={c} />)}
        </svg>
    );
}
