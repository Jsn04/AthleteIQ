import React from 'react';
import { contactsOf } from './profile';

/**
 * Who to call about an athlete, and what to know first. A record that did not
 * load says so: it must never read as "no medical notes".
 */
export default function CoachContacts({ row, name, gym, onRetry }) {
    const first = name.split(' ')[0];
    const box = (children) => (
        <section className="rounded-2xl p-4 sm:p-6 border border-line">
            <h2 className="t-sub mb-6">Medical notes and contacts</h2>
            {children}
        </section>
    );
    if (row === undefined) return box(<p className="text-soft t-label">Loading...</p>);
    if (row === null) return box(
        <p className="text-soft t-label">
            {first}'s medical notes and contacts didn't load.{' '}
            <button type="button" onClick={onRetry} className="text-ink hover:text-ink font-semibold">Try again</button>
        </p>,
    );

    const { medical, emergency, parent, own } = contactsOf(row, gym);
    const person = (label, { name: who, phone }) => (
        <div key={label} className="min-w-0">
            <dt className="text-soft t-label">{label}</dt>
            <dd className="t-body mt-1">
                {who && <span className="block font-semibold break-words">{who}</span>}
                {phone && <a href={`tel:${phone.replace(/[^\d+]/g, '')}`} className="underline underline-offset-4 decoration-edge hover:decoration-ink tabular-nums">{phone}</a>}
                {!who && !phone && <span className="text-soft">Not added yet</span>}
            </dd>
        </div>
    );
    return box(
        <dl className="grid sm:grid-cols-2 xl:grid-cols-4 gap-6">
            <div className="min-w-0">
                <dt className={`t-label ${medical ? 'text-easy font-semibold' : 'text-soft'}`}>Medical notes</dt>
                <dd className={`t-body mt-1 whitespace-pre-line break-words ${medical ? 'font-semibold' : 'text-soft'}`}>{medical || 'Not added yet'}</dd>
            </div>
            {person('In an emergency', emergency)}
            {(!gym || parent.name || parent.phone) && person('Parent', parent)}
            {person(`${first}'s phone`, own)}
        </dl>,
    );
}
