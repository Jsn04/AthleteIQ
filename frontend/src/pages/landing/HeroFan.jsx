import React, { useEffect, useRef, useState } from 'react';
import { prefersStill } from '../../components/motion/useInView';
import still from '../../assets/hero/fan.webp';

const idle = (go) => (window.requestIdleCallback ? window.requestIdleCallback(go, { timeout: 1500 }) : setTimeout(go, 300));

/** Whether this browser can draw it, asked before any 3D is downloaded. */
const canDraw = () => {
    try {
        const gl = document.createElement('canvas').getContext('webgl2', { failIfMajorPerformanceCaveat: true });
        gl?.getExtension('WEBGL_lose_context')?.loseContext();
        return !!gl;
    } catch { return false; }
};

/**
 * Five real screens of the app as a fan of glass cards. The 3D comes after the
 * words are on the page; without WebGL, or for people who want less motion or
 * less data, there is a picture of the same fan instead.
 */
export default function HeroFan({ className = '' }) {
    const box = useRef(null);
    const [flat, setFlat] = useState(() => prefersStill() || !!navigator.connection?.saveData || !canDraw());
    const [ready, setReady] = useState(false);

    useEffect(() => {
        if (flat) return undefined;
        let gone = false;
        let clear = null;
        const words = document.fonts?.ready || Promise.resolve();
        words.then(() => new Promise((go) => setTimeout(go, 1250))).then(() => new Promise(idle)) // the headline has arrived
            .then(() => (gone ? null : import('./fan')))
            .then((m) => (m && !gone ? m.default(box.current, { onReady: () => !gone && setReady(true), onLost: () => !gone && setFlat(true) }) : null))
            .then((end) => { if (gone) end?.(); else clear = end; })
            .catch(() => { if (!gone) setFlat(true); });
        return () => { gone = true; clear?.(); };
    }, [flat]);

    return (
        <div className={className} role="img" aria-label="Five screens of AthleteIQ: the check-in, an athlete's day, the coach's squad, the session planner and the parent view">
            <div className="hero-move h-full w-full">{flat ? <img src={still} alt="" width="1196" height="1224" decoding="async" className="h-full w-full object-contain" />
                : <div ref={box} className="hero-canvas h-full w-full" style={{ opacity: ready ? 1 : 0 }} />}</div>
        </div>
    );
}
