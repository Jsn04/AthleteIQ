import React, { useRef } from 'react';

/** Leans a few degrees towards the pointer, and settles back on leave. */
export default function Tilt({ children, className = '', max = 7, ...rest }) {
    const ref = useRef(null);
    const lean = (e) => {
        const el = ref.current;
        if (!el) return;
        const r = el.getBoundingClientRect();
        const x = (e.clientX - r.left) / r.width - 0.5;
        const y = (e.clientY - r.top) / r.height - 0.5;
        el.style.transform = `perspective(700px) rotateX(${(-y * max).toFixed(2)}deg) rotateY(${(x * max).toFixed(2)}deg) translateY(-3px)`;
    };
    const rest0 = () => { if (ref.current) ref.current.style.transform = ''; };
    return (
        <div ref={ref} onPointerMove={lean} onPointerLeave={rest0} className={`tilt ${className}`} {...rest}>
            {children}
        </div>
    );
}
