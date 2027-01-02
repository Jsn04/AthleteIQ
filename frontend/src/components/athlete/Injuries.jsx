import React from 'react';

const STATUS = { active: ['Active', 'text-rose-300'], recovering: ['Recovering', 'text-amber-300'] };
const dayOf = (iso) => new Date(iso).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });

/** What hurts, the worst first. */
export default function Injuries({ list }) {
    if (!list.length) return null;
    const sorted = [...list].sort((a, b) => (a.status === 'active' ? 0 : 1) - (b.status === 'active' ? 0 : 1));
    return (
        <section>
            <h2 className="text-xl font-bold tracking-tight text-white mb-3">{list.length === 1 ? 'Injury' : 'Injuries'}</h2>
            <ul>
                {sorted.map((i) => {
                    const [label, tone] = STATUS[i.status] || ['Healed', 'text-emerald-300'];
                    return (
                        <li key={i.id} className="flex flex-wrap items-baseline gap-x-6 gap-y-1 py-4 border-b border-gray-700/70">
                            <span className="font-semibold text-gray-100">{i.body_part}{i.injury_type && `, ${i.injury_type.toLowerCase()}`}</span>
                            <span className={`font-semibold ${tone}`}>{label}</span>
                            <span className="text-gray-400">Since {dayOf(i.date_occurred)}{i.severity && `, ${i.severity}`}</span>
                            {i.notes && <span className="text-gray-300 sm:ml-auto">{i.notes}</span>}
                        </li>
                    );
                })}
            </ul>
        </section>
    );
}
