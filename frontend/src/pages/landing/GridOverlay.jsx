import React, { useEffect, useState } from 'react';

const typing = (el) => el?.closest?.('input, textarea, select, [contenteditable]');

/** The page's columns, drawn over it. G switches them on and off. Development only. */
export default function GridOverlay() {
    const [on, setOn] = useState(false);
    useEffect(() => {
        const key = (e) => { if (e.key.toLowerCase() === 'g' && !e.metaKey && !e.ctrlKey && !e.altKey && !typing(e.target)) setOn((v) => !v); };
        window.addEventListener('keydown', key);
        return () => window.removeEventListener('keydown', key);
    }, []);
    if (!on) return null;
    return (
        <div data-grid-overlay aria-hidden="true" className="fixed inset-0 z-50 pointer-events-none">
            <div className="cols h-full">
                {/* On phones only the first four are shown. */}
                {Array.from({ length: 12 }, (_, i) => <span key={i} className={`h-full bg-rose-500/15 border-x border-rose-400/50 ${i > 3 ? 'hidden md:block' : ''}`} style={{ gridColumn: 'auto' }} />)}
            </div>
        </div>
    );
}
