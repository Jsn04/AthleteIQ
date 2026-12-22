import React from 'react';
import { useInView } from './useInView';

const EASE = 'cubic-bezier(.2,.8,.2,1)';

/**
 * Fades its children in while they rise into place, the first time they are
 * seen. Neighbours with a rising `index` follow one another.
 */
export default function Reveal({ children, index = 0, y = 24, className = '', style, ...rest }) {
    const [ref, seen] = useInView();
    const delay = Math.min(index, 6) * 70;
    return (
        <div
            ref={ref}
            className={className}
            style={{
                opacity: seen ? 1 : 0,
                transform: seen ? 'none' : `translateY(${y}px)`,
                transition: `opacity .7s ${EASE} ${delay}ms, transform .7s ${EASE} ${delay}ms`,
                willChange: seen ? 'auto' : 'opacity, transform',
                ...style,
            }}
            {...rest}
        >
            {children}
        </div>
    );
}
