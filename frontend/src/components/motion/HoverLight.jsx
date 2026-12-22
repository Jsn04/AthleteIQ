import React, { useRef } from 'react';

/**
 * A card that lifts a little under the mouse, with a soft indigo light that
 * follows the pointer across it. Touch screens and reduced motion get a
 * plain card (the styles live in landing.css).
 */
export default function HoverLight({ children, className = '', as: Tag = 'div', ...rest }) {
    const ref = useRef(null);
    const move = (e) => {
        const el = ref.current;
        if (!el) return;
        const r = el.getBoundingClientRect();
        el.style.setProperty('--mx', `${e.clientX - r.left}px`);
        el.style.setProperty('--my', `${e.clientY - r.top}px`);
    };
    return (
        <Tag ref={ref} onPointerMove={move} className={`hl ${className}`} {...rest}>
            {children}
        </Tag>
    );
}
