import React, { useEffect, useState } from 'react';
import { prefersStill } from './useInView';

/**
 * A headline whose words rise into place one after another from behind an
 * invisible line. `lines` is a list of lines; each word is a string or
 * { t: 'ATHLETE.', c: 'shimmer-text' } for a word with its own class.
 */
export default function RisingWords({ lines, delay = 120, step = 85, className = '', as: Tag = 'h1' }) {
    const [on, setOn] = useState(prefersStill());
    useEffect(() => {
        if (on) return undefined;
        const id = setTimeout(() => setOn(true), 30);
        return () => clearTimeout(id);
    }, [on]);

    let n = 0;
    return (
        <Tag className={className}>
            {lines.map((line, li) => (
                <span key={li} className="block">
                    {line.map((w, wi) => {
                        const word = typeof w === 'string' ? { t: w } : w;
                        const i = n++;
                        return (
                            <React.Fragment key={wi}>
                                <span className="inline-block overflow-hidden align-bottom" style={{ paddingBottom: '.06em', marginBottom: '-.06em' }}>
                                    <span
                                        className={`inline-block ${word.c || ''}`}
                                        style={{
                                            transform: on ? 'none' : 'translateY(112%)',
                                            transition: `transform .85s cubic-bezier(.2,.8,.2,1) ${delay + i * step}ms`,
                                        }}
                                    >
                                        {word.t}
                                    </span>
                                </span>
                                {wi < line.length - 1 ? ' ' : null}
                            </React.Fragment>
                        );
                    })}
                </span>
            ))}
        </Tag>
    );
}
