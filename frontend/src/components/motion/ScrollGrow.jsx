import React from 'react';
import { useScrollProgress } from './useInView';

/**
 * A wide band that grows to its full width as it is scrolled up: it starts
 * a little narrower, with rounder corners, and settles flat to the edges.
 */
export default function ScrollGrow({ children, className = '', from = 0.92 }) {
    const [ref, p] = useScrollProgress({ until: 0.45 });
    const s = from + (1 - from) * p;
    return (
        <div
            ref={ref}
            className={className}
            style={{ transform: `scale(${s.toFixed(4)})`, borderRadius: `${(36 - 20 * p).toFixed(1)}px` }}
        >
            {children}
        </div>
    );
}
