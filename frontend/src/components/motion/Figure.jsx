import React, { useEffect, useRef, useState } from 'react';
import { prefersStill } from './useInView';

const DURATION = 650;

/** Splits "72/100" into 72 and "/100", and "1.25" into 1.25 with two places. */
const parse = (value) => {
    const m = /^(-?\d+(?:\.(\d+))?)([\s\S]*)$/.exec(String(value ?? ''));
    return m ? { number: Number(m[1]), places: (m[2] || '').length, rest: m[3] } : null;
};

/**
 * A number that counts up when it first appears and glides to its new value
 * when the data refreshes. Anything that does not start with a number, such
 * as the dash for "no data yet", is shown as it is.
 */
export default function Figure({ value }) {
    const parsed = parse(value);
    const target = parsed ? parsed.number : null;
    const [shown, setShown] = useState(prefersStill() ? target : 0);
    const current = useRef(prefersStill() ? target : 0);

    useEffect(() => {
        if (target == null) return undefined;
        const start = current.current ?? 0;
        if (prefersStill() || start === target) {
            current.current = target;
            setShown(target);
            return undefined;
        }
        let raf;
        let began;
        const tick = (now) => {
            if (began === undefined) began = now;
            const t = Math.min(1, (now - began) / DURATION);
            current.current = t < 1 ? start + (target - start) * (1 - Math.pow(1 - t, 3)) : target;
            setShown(current.current);
            if (t < 1) raf = requestAnimationFrame(tick);
        };
        raf = requestAnimationFrame(tick);
        return () => cancelAnimationFrame(raf);
    }, [target]);

    if (!parsed) return <>{value}</>;
    return <>{(shown ?? 0).toFixed(parsed.places)}{parsed.rest}</>;
}
