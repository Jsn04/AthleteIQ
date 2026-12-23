import React from 'react';
import { useInView } from './useInView';

/** Holds a chart's place, and draws it when it is on screen to be watched. */
export default function WhenSeen({ height, children }) {
    const [ref, seen] = useInView({ edge: 0.1 });
    return <div ref={ref} style={{ height }}>{seen ? children : null}</div>;
}
