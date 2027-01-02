import React, { useState } from 'react';
import { useLive } from '../../data';
import { whatsappNumber } from './profile';

/** The code for one athlete's parents, and sending it to them. Only a coach can open it. */
export default function ParentCode({ athlete, academyId }) {
    const [copied, setCopied] = useState(false);
    const got = useLive(athlete?.id && `/auth/parent-code/${athlete.id}`, { academy_id: academyId }, { fresh: 600000 });
    const code = got.data?.code;
    if (!athlete) return null;
    const first = athlete.name.split(' ')[0];
    const nice = code ? `${code.slice(0, 3)} ${code.slice(3)}` : '';
    const text = `Hello! You can follow ${first}'s training, how they feel and the weekly report here:\n${window.location.origin}/family/${academyId}\n\nType ${first}'s full name (${athlete.name}) and this code: ${nice}\n\nThe code opens only ${first}'s page, so please keep it to yourself.`;
    const number = whatsappNumber(athlete.parent_phone);
    const copy = async () => {
        try { await navigator.clipboard.writeText(text); setCopied(true); setTimeout(() => setCopied(false), 2500); } catch { window.prompt('Copy this message:', text); }
    };
    return (
        <section className="rounded-2xl p-4 sm:p-6 border border-line flex flex-wrap items-center gap-x-6 gap-y-4">
            <div className="flex-1 min-w-[220px]">
                <h2 className="t-sub">Parent code</h2>
                <p className="t-label text-soft mt-1">Opens only {first}'s page. Give it to {first}'s parents and nobody else.</p>
            </div>
            <p className="t-sub tabular-nums !tracking-[0.1em]" aria-live="polite">{nice || (got.failed ? <button type="button" onClick={got.reload} className="t-body text-ink underline">Try again</button> : '···')}</p>
            <div className="flex gap-2">
                <button type="button" disabled={!code} onClick={copy} className="btn-line">{copied ? 'Copied' : 'Copy message'}</button>
                <a href={code ? `https://wa.me/${number || ''}?text=${encodeURIComponent(text)}` : undefined} target="_blank" rel="noopener noreferrer" className="btn-line">Send on WhatsApp</a>
            </div>
        </section>
    );
}
