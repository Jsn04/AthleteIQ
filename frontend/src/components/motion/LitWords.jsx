import React, { useEffect, useRef } from 'react';
import { clamp, onScroll } from './frame';
import { prefersStill } from './useInView';

const DIM = 0.66; // still easy to read

/** A sentence whose words light up one by one as it is scrolled up. */
export default function LitWords({ text, className = '', until = 0.3 }) {
    const box = useRef(null);
    const words = text.split(' ');
    useEffect(() => {
        if (prefersStill()) return undefined;
        const spans = [...box.current.children];
        return onScroll((y, vh) => {
            const { top } = box.current.getBoundingClientRect();
            const lit = clamp((vh - top) / (vh * (1 - until))) * spans.length * 1.15;
            return () => spans.forEach((s, i) => { s.style.opacity = DIM + (1 - DIM) * clamp(lit - i); });
        });
    }, [text, until]);
    return <p ref={box} className={className}>{words.map((w, i) => <span key={i}>{w}{i < words.length - 1 ? ' ' : ''}</span>)}</p>;
}
