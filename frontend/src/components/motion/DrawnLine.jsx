import React from 'react';
import { useInView } from './useInView';

/** A thin line that draws itself from left to right once it is seen. */
export default function DrawnLine({ className = '', delay = 0, duration = 1100 }) {
    const [ref, seen] = useInView({ edge: 0.05 });
    return (
        <div
            ref={ref}
            className={className}
            style={{
                transformOrigin: 'left center',
                transform: seen ? 'scaleX(1)' : 'scaleX(0)',
                transition: `transform ${duration}ms cubic-bezier(.6,0,.2,1) ${delay}ms`,
            }}
        />
    );
}
