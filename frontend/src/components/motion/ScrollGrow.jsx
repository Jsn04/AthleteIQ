import React, { useEffect, useRef } from 'react';
import { clamp, onScroll } from './frame';
import { prefersStill } from './useInView';

/** A wide band that grows to its full width as it is scrolled up. */
export default function ScrollGrow({ children, className = '', from = 0.92 }) {
    const box = useRef(null);
    useEffect(() => {
        if (prefersStill()) return undefined;
        const el = box.current;
        return onScroll((y, vh) => {
            const p = clamp((vh - el.parentElement.getBoundingClientRect().top) / (vh * 0.55));
            return () => { el.style.transform = `scale(${(from + (1 - from) * p).toFixed(4)})`; };
        });
    }, [from]);
    return <div ref={box} className={className}>{children}</div>;
}
