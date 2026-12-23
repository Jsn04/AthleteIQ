import React from 'react';
import { contactsOf } from './profile';

/**
 * Who to call about an athlete, and what to know first. A record that did not
 * load says so: it must never read as "no medical notes".
 */
export default function CoachContacts({ row, name, gym, onRetry }) {
    const first = name.split(' ')[0];
    const box = (children) => (
        <section className="bg-gray-800 rounded-2xl p-5 border border-gray-700 mb-8">
            <h2 className="text-xs font-black uppercase tracking-widest text-gray-500 mb-4">Medical notes and contacts</h2>
            {children}
        </section>
    );
    if (row === undefined) return box(<p className="text-gray-400 text-sm">Loading...</p>);
    if (row === null) return box(
        <p className="text-gray-300 text-sm">
            {first}'s medical notes and contacts didn't load.{' '}
            <button type="button" onClick={onRetry} className="text-indigo-400 hover:text-indigo-300 font-bold">Try again</button>
        </p>,
    );

    const { medical, emergency, parent, own } = contactsOf(row, gym);
    const person = (label, { name: who, phone }) => (
        <div key={label} className="bg-gray-900/50 rounded-xl px-4 py-3 border border-gray-700/50 min-w-0">
            <p className="text-gray-400 text-xs mb-1">{label}</p>
            {who && <p className="text-white text-sm font-bold break-words">{who}</p>}
            {phone && <a href={`tel:${phone.replace(/[^\d+]/g, '')}`} className="text-indigo-400 hover:text-indigo-300 text-sm font-bold">{phone}</a>}
            {!who && !phone && <p className="text-gray-500 text-sm">Not added yet</p>}
        </div>
    );
    return box(
        <>
            <div className={`rounded-xl px-4 py-3 border mb-3 ${medical ? 'bg-amber-500/10 border-amber-500/30' : 'bg-gray-900/50 border-gray-700/50'}`}>
                <p className={`text-xs mb-1 ${medical ? 'text-amber-300 font-bold' : 'text-gray-400'}`}>Medical notes</p>
                <p className={`text-sm whitespace-pre-line break-words ${medical ? 'text-white' : 'text-gray-500'}`}>{medical || 'Not added yet'}</p>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                {person('In an emergency', emergency)}
                {(!gym || parent.name || parent.phone) && person('Parent', parent)}
                {person(`${first}'s phone`, own)}
            </div>
        </>,
    );
}
