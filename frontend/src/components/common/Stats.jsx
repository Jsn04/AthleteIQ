import React, { useState } from 'react';
import Figure from '../motion/Figure';

const COLS = { 2: 'lg:grid-cols-2', 3: 'lg:grid-cols-3', 4: 'lg:grid-cols-4', 5: 'lg:grid-cols-5' };

/**
 * A page's few numbers on one sheet. Each is { label, value, tone, sub, subTone, info }.
 * `info` is explained under the sheet when asked for.
 */
export default function Stats({ items, className = '', three = false }) {
    const [open, setOpen] = useState(null);
    const told = items.find((i) => i.label === open);
    return (
        <div className={className}>
            <dl className={`sheet grid ${three ? 'grid-cols-3' : 'grid-cols-2'} ${COLS[items.length] || ''} gap-x-6 overflow-hidden rounded-2xl ring-1 ring-line`}>
                {items.map(({ label, value, tone = '', sub, subTone, info }) => (
                    <div key={label} className={`relative flex flex-col ${three ? 'py-4 px-4 -mr-4 sm:mr-0 sm:p-6' : 'p-4 sm:p-6'}`}>
                        <dt className="flex items-center gap-2 text-soft t-label min-h-[24px]">{label}
                            {info && <button type="button" aria-label={`About ${label}`} aria-expanded={open === label} onClick={() => setOpen(open === label ? null : label)} className="h-6 w-6 shrink-0 flex items-center justify-center rounded-full border border-edge hover:border-soft hover:text-ink">i</button>}
                        </dt>
                        <dd className={`t-title mt-2 ${tone}`}><Figure value={value} /></dd>
                        {sub && <dd className={`t-label mt-2 ${subTone ?? (tone || 'text-soft')}`}>{sub}</dd>}
                    </div>
                ))}
            </dl>
            {told && <p className="drop-in text-soft t-label mt-4 max-w-[40rem]">{told.info}</p>}
        </div>
    );
}
