import React from 'react';
import { useScrollProgress } from './useInView';

/** A sentence whose words light up one by one as it is scrolled up. */
export default function LitWords({ text, className = '', until = 0.3 }) {
    const [ref, p] = useScrollProgress({ until });
    const words = text.split(' ');
    const lit = p * words.length * 1.15;
    return (
        <p ref={ref} className={className}>
            {words.map((w, i) => {
                const k = Math.min(1, Math.max(0, lit - i));
                return (
                    <span
                        key={i}
                        style={{
                            color: `rgba(238,240,255,${0.2 + 0.8 * k})`,
                            transition: 'color .25s linear',
                        }}
                    >
                        {w}{i < words.length - 1 ? ' ' : ''}
                    </span>
                );
            })}
        </p>
    );
}
