import React, { useEffect, useRef } from 'react';
import { prefersStill } from './useInView';

/**
 * A thin indigo line across the top that fills as the page is read, with an
 * athlete running along the bottom edge at the same pace. The runner's legs
 * only move while the page is scrolling.
 */
export default function ScrollProgress() {
    const bar = useRef(null);
    const runner = useRef(null);

    useEffect(() => {
        if (prefersStill()) return undefined;
        let raf = 0;
        let timer = 0;
        const update = () => {
            raf = 0;
            const max = document.documentElement.scrollHeight - window.innerHeight;
            const p = max > 0 ? Math.min(1, Math.max(0, window.scrollY / max)) : 0;
            if (bar.current) bar.current.style.transform = `scaleX(${p})`;
            if (runner.current) {
                runner.current.style.transform = `translateX(${(p * (window.innerWidth - 44)).toFixed(1)}px)`;
                runner.current.classList.add('running');
                clearTimeout(timer);
                timer = setTimeout(() => runner.current && runner.current.classList.remove('running'), 140);
            }
        };
        const ask = () => { if (!raf) raf = requestAnimationFrame(update); };
        update();
        window.addEventListener('scroll', ask, { passive: true });
        window.addEventListener('resize', ask);
        return () => {
            window.removeEventListener('scroll', ask);
            window.removeEventListener('resize', ask);
            if (raf) cancelAnimationFrame(raf);
            clearTimeout(timer);
        };
    }, []);

    if (prefersStill()) return null;
    return (
        <>
            <div className="fixed top-0 left-0 right-0 h-[2px] z-50 pointer-events-none">
                <div ref={bar} className="h-full origin-left bg-accent" style={{ transform: 'scaleX(0)' }} />
            </div>
            <div className="fixed bottom-0 left-0 right-0 h-8 z-40 pointer-events-none hidden sm:block">
                <div className="absolute bottom-0 left-0 right-0 h-px bg-line" />
                <div ref={runner} className="runner absolute bottom-px left-0" aria-hidden="true">
                    <svg viewBox="0 0 11 14" width="22" height="28" shapeRendering="crispEdges">
                        <rect x="4" y="0" width="4" height="4" fill="rgb(var(--ink))" />
                        <rect x="3" y="4" width="5" height="5" fill="rgb(var(--accent))" />
                        <rect x="2" y="5" width="1" height="3" fill="rgb(var(--soft))" className="arm-a" />
                        <rect x="8" y="5" width="1" height="3" fill="rgb(var(--soft))" className="arm-b" />
                        <g className="leg-a"><rect x="3" y="9" width="2" height="4" fill="rgb(var(--soft))" /><rect x="3" y="13" width="3" height="1" fill="rgb(var(--ink))" /></g>
                        <g className="leg-b"><rect x="6" y="9" width="2" height="4" fill="rgb(var(--soft))" /><rect x="6" y="13" width="3" height="1" fill="rgb(var(--ink))" /></g>
                    </svg>
                </div>
            </div>
        </>
    );
}
