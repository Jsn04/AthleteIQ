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
