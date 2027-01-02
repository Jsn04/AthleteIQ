import React, { useState } from 'react';
import api from '../../api';
import { Go, Problem } from '../../pages/landing/Form';
import { Field } from './ProfileFields';
import { reason } from './profile';

/**
 * For an athlete who forgot their password. The academy's password is asked
 * for again, and the server gives back a temporary one, shown this once.
 */
export default function ResetPassword({ academyId, athlete }) {
    const first = athlete.name.split(' ')[0];
    const [open, setOpen] = useState(false);
    const [typed, setTyped] = useState('');
    const [wrong, setWrong] = useState('');
    const [error, setError] = useState('');
    const [state, setState] = useState('idle');
    const busy = state === 'busy';
    const [given, setGiven] = useState('');
    const [copied, setCopied] = useState(false);

    const show = (on) => { setOpen(on); setTyped(''); setWrong(''); setError(''); setGiven(''); setCopied(false); setState('idle'); };

    const reset = async (e) => {
        e.preventDefault();
        if (busy) return;
        if (!typed) { setWrong("Enter your academy's password."); return; }
        setState('busy');
        setError('');
        try {
            const { data } = await api.post('/auth/athlete-reset', {
                academy_id: academyId, athlete_id: String(athlete.id), academy_password: typed,
            }, { timeout: 90000 });
            setTyped('');
            setState('idle');
            setGiven(data.password);
        } catch (err) {
            setState('failed');
            const status = err?.response?.status;
            if (status === 403) setWrong(reason(err, "That isn't the academy's password."));
            else if (status === 429) setError('Too many tries. Wait a minute and try again.');
            else setError(reason(err, "The password wasn't reset. Check your connection and try again."));
        }
    };

    const copy = async () => {
        try { await navigator.clipboard.writeText(given); setCopied(true); } catch { /* it can still be read */ }
    };
    const quiet = 'btn-line';

    return (
        <section className="rounded-2xl p-4 sm:p-6 border border-line">
            <h2 className="t-sub mb-4">Sign-in</h2>
            {given ? (
                <div className="drop-in max-w-md" role="status">
                    <p className="text-soft t-label mb-4">{first}'s temporary password:</p>
                    <div className="flex items-center gap-4 flex-wrap">
                        <code className="border border-line rounded-xl px-4 py-2 t-body font-semibold text-ink select-all">{given}</code>
                        <button type="button" onClick={copy} className={quiet}>{copied ? 'Copied' : 'Copy'}</button>
                        <button type="button" onClick={() => show(false)} className={quiet}>Done</button>
                    </div>
                    <p className="text-soft t-label mt-4">Give it to {first} now, as it won't be shown again. They log in with their full name and this, then change it in their profile.</p>
                </div>
            ) : open ? (
                <form onSubmit={reset} noValidate className="drop-in max-w-md space-y-4">
                    <Field label="Your academy's password" type="password" autoFocus autoComplete="off" value={typed} error={wrong}
                        onChange={(e) => { setTyped(e.target.value); setWrong(''); setError(''); setState('idle'); }} />
                    <p className="text-soft t-label">The one used to sign in to the academy. {first}'s old password stops working.</p>
                    <Problem>{error}</Problem>
                    <div className="flex gap-4">
                        <button type="button" disabled={busy} onClick={() => show(false)} className={quiet}>Cancel</button>
                        <Go state={state} busy="Resetting...">Give a new password</Go>
                    </div>
                </form>
            ) : (
                <div className="flex justify-between items-center gap-4 flex-wrap">
                    <p className="text-soft t-label">If {first} forgot their password, you can give them a new one.</p>
                    <button type="button" onClick={() => show(true)} className={quiet}>Reset password</button>
                </div>
            )}
        </section>
    );
}
