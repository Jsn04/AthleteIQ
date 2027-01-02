import React, { useEffect, useRef, useState } from 'react';
import { onScroll } from './frame';
import { prefersStill } from './useInView';

const TOP = 72; // the menu

/**
 * Holds its content in place for one screen of scrolling and tells it how far
 * that is, in `steps`. `children` is a function of the step: 0 to `steps`, or
 * null where nothing is held (less motion, or a screen too short to show it).
 */
export default function Pinned({ steps, className = '', children }) {
    const track = useRef(null);
    const pin = useRef(null);
    const space = useRef(null);
    const [step, setStep] = useState(prefersStill() ? null : 0);
    useEffect(() => {
        if (prefersStill()) return undefined;
        return onScroll((y, vh) => {
            const tall = pin.current.offsetHeight;
            const room = vh - TOP;
            const fits = tall <= room + 90;
            const top = Math.round(Math.max(TOP + 8, TOP + (room - tall) / 2));
            const p = (top - track.current.getBoundingClientRect().top) / vh;
            return () => {
                space.current.style.height = fits ? '100vh' : '';
                pin.current.style.position = fits ? 'sticky' : '';
                pin.current.style.top = `${top}px`;
                setStep(fits ? Math.min(steps, Math.max(0, Math.floor(p * (steps + 0.6) + 0.3))) : null);
            };
        });
    }, [steps]);
    return <div ref={track} className={className}><div ref={pin}>{children(step)}</div><div ref={space} /></div>;
}
