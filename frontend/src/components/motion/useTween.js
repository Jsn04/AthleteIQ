import { useEffect, useRef, useState } from 'react';
import { prefersStill } from './useInView';

/** Numbers that glide to their new values. Takes and gives a list of the same length. */
export default function useTween(to, ms = 600) {
    const key = to.join();
    const [now, setNow] = useState(to);
    const at = useRef(to);
    useEffect(() => {
        const end = key.split(',').map(Number);
        if (prefersStill() || at.current.length !== end.length) { at.current = end; setNow(end); return undefined; }
        const from = at.current;
        const began = performance.now();
        let raf = requestAnimationFrame(function step(t) {
            const p = Math.min(1, Math.max(0, (t - began) / ms));
            const e = 1 - (1 - p) ** 4;
            at.current = end.map((v, i) => from[i] + (v - from[i]) * e);
            setNow(at.current);
            if (p < 1) raf = requestAnimationFrame(step);
        });
        return () => cancelAnimationFrame(raf);
    }, [key, ms]);
    return now;
}
