import React, { useEffect, useRef, useState } from 'react';
import { useInView, prefersStill } from './useInView';

/**
 * A whole number that counts up to `value` once it is on screen, and glides
 * to new values after that. `suffix` stays beside it ("+", " min").
 */
export default function CountUp({ value, suffix = '', duration = 1300, className = '' }) {
    const [ref, seen] = useInView({ edge: 0.05 });
    const [shown, setShown] = useState(prefersStill() ? value : 0);
    const from = useRef(prefersStill() ? value : 0);

    useEffect(() => {
        if (!seen) return undefined;
        if (prefersStill()) { setShown(value); return undefined; }
        const start = performance.now();
        const a = from.current;
        let raf;
        const tick = (now) => {
            const t = Math.min(1, (now - start) / duration);
            const eased = 1 - Math.pow(1 - t, 3);
            const v = a + (value - a) * eased;
            setShown(v);
            if (t < 1) raf = requestAnimationFrame(tick);
            else from.current = value;
        };
        raf = requestAnimationFrame(tick);
        return () => cancelAnimationFrame(raf);
    }, [seen, value, duration]);

    return <span ref={ref} className={className}>{Math.round(shown)}{suffix}</span>;
}
