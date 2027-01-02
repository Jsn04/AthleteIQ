import React, { useEffect, useState } from 'react';
import { prefersStill } from './useInView';

// Pairs the font sets closer, which letters on their own would lose (Archivo, narrow).
const CLOSER = { AT: -0.062, RY: -0.01 };
let played = false; // once for a visit, not again on the way back from another page

/**
 * A headline whose letters arrive one after another, from the left. `lines` is
 * a list of lines of words; a word is a string or { t, c } with its own class.
 * They wait for their font, a second at most. Screen readers get the whole
 * sentence. The waiting and the movement are CSS (landing.css), so the letters
 * end up in place whatever happens to the script.
 */
export default function LetterReveal({ lines, className = '' }) {
    const [step, setStep] = useState(() => (played || prefersStill() ? '' : 'waiting'));
    useEffect(() => {
        played = true;
        if (step !== 'waiting') return undefined;
        let gone = false;
        const go = () => { if (!gone) setStep('letters'); };
        const late = setTimeout(go, 1000);
        (document.fonts?.load("800 1em Archivo", 'KNOW') || Promise.resolve()).then(go, go);
        return () => { gone = true; clearTimeout(late); };
    }, [step]);
    const words = lines.map((line) => line.map((w) => (typeof w === 'string' ? { t: w } : w)));
    let n = 0;
    return (
        <h1 className={className} aria-label={words.flat().map((w) => w.t).join(' ')}>
            <span aria-hidden="true" className={step}>
                {words.map((line, l) => (
                    <span key={l} className="block">
                        {line.map(({ t, c = '' }, k) => (
                            <React.Fragment key={t}>
                                {k > 0 && ' '}
                                <span className={`word inline-block whitespace-nowrap ${c}`}>
                                    {[...t].map((letter, i) => <span key={i} className="inline-block" style={{ '--n': n++, marginLeft: CLOSER[t[i - 1] + letter] ? `${CLOSER[t[i - 1] + letter]}em` : undefined }}>{letter}</span>)}
                                </span>
                            </React.Fragment>
                        ))}
                    </span>
                ))}
            </span>
        </h1>
    );
}
