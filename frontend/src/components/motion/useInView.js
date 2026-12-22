import { useEffect, useRef, useState } from 'react';

/** True when the visitor's device asks for less motion. */
export const prefersStill = () =>
    typeof window !== 'undefined' &&
    window.matchMedia &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/**
 * Becomes true the first time the element is on screen, then stays true.
 * Things move once, when the visitor reaches them. With reduced motion on,
 * it is true straight away so nothing waits to appear.
 */
export function useInView({ edge = 0.12 } = {}) {
    const ref = useRef(null);
    const [seen, setSeen] = useState(prefersStill);

    useEffect(() => {
        if (seen) return undefined;
        const el = ref.current;
        if (!el || typeof IntersectionObserver === 'undefined') {
            setSeen(true);
            return undefined;
        }
        const io = new IntersectionObserver(
            ([entry]) => {
                if (entry.isIntersecting) {
                    setSeen(true);
                    io.disconnect();
                }
            },
            { rootMargin: `0px 0px -${Math.round(edge * 100)}% 0px` },
        );
        io.observe(el);
        return () => io.disconnect();
    }, [seen, edge]);

    return [ref, seen];
}

/**
 * How far an element has come up the screen: 0 as it enters at the bottom,
 * 1 once its top reaches `until` of the viewport height. Follows the scroll
 * exactly, so it is still whenever the page is.
 */
export function useScrollProgress({ until = 0.35 } = {}) {
    const ref = useRef(null);
    const [p, setP] = useState(prefersStill() ? 1 : 0);

    useEffect(() => {
        if (prefersStill()) return undefined;
        let raf = 0;
        const measure = () => {
            raf = 0;
            const el = ref.current;
            if (!el) return;
            const vh = window.innerHeight;
            const top = el.getBoundingClientRect().top;
            const start = vh;
            const end = vh * until;
            const next = Math.min(1, Math.max(0, (start - top) / (start - end)));
            setP(prev => (Math.abs(prev - next) < 0.004 ? prev : next));
        };
        const ask = () => { if (!raf) raf = requestAnimationFrame(measure); };
        measure();
        window.addEventListener('scroll', ask, { passive: true });
        window.addEventListener('resize', ask);
        return () => {
            window.removeEventListener('scroll', ask);
            window.removeEventListener('resize', ask);
            if (raf) cancelAnimationFrame(raf);
        };
    }, [until]);

    return [ref, p];
}
