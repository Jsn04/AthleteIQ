import React, { useState } from 'react';
import api from '../../api';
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
    const [busy, setBusy] = useState(false);
    const [given, setGiven] = useState('');
    const [copied, setCopied] = useState(false);

    const show = (on) => { setOpen(on); setTyped(''); setWrong(''); setError(''); setGiven(''); setCopied(false); };

    const reset = async (e) => {
        e.preventDefault();
        if (busy) return;
        if (!typed) { setWrong("Enter your academy's password."); return; }
        setBusy(true);
        setError('');
        try {
            const { data } = await api.post('/auth/athlete-reset', {
                academy_id: academyId, athlete_id: String(athlete.id), academy_password: typed,
            }, { timeout: 90000 });
            setTyped('');
            setGiven(data.password);
        } catch (err) {
            const status = err?.response?.status;
            if (status === 403) setWrong(reason(err, "That isn't the academy's password."));
            else if (status === 429) setError('Too many tries. Wait a minute and try again.');
            else setError(reason(err, "The password wasn't reset. Check your connection and try again."));
        } finally { setBusy(false); }
    };

    const copy = async () => {
        try { await navigator.clipboard.writeText(given); setCopied(true); } catch { /* it can still be read */ }
    };
    const quiet = 'border border-gray-600 text-gray-200 hover:border-gray-400 px-4 py-2.5 rounded-xl text-sm font-bold transition';

    return (
        <section className="mt-10 bg-gray-800 rounded-2xl p-6 border border-gray-700">
            <h2 className="text-xs font-black uppercase tracking-widest text-gray-500 mb-4">Sign-in</h2>
            {given ? (
                <div className="drop-in max-w-md" role="status">
                    <p className="text-gray-300 text-sm mb-3">{first}'s temporary password:</p>
                    <div className="flex items-center gap-3 flex-wrap">
                        <code className="bg-gray-900 border border-gray-700 rounded-xl px-4 py-2.5 text-xl font-bold text-white select-all">{given}</code>
                        <button type="button" onClick={copy} className={quiet}>{copied ? 'Copied' : 'Copy'}</button>
                        <button type="button" onClick={() => show(false)} className={quiet}>Done</button>
                    </div>
                    <p className="text-gray-400 text-sm mt-3 leading-relaxed">Give it to {first} now, as it won't be shown again. They log in with their full name and this, then change it in their profile.</p>
                </div>
            ) : open ? (
                <form onSubmit={reset} noValidate className="drop-in max-w-md space-y-4">
                    <Field label="Your academy's password" type="password" autoFocus autoComplete="off" value={typed} error={wrong}
                        onChange={(e) => { setTyped(e.target.value); setWrong(''); setError(''); }} />
                    <p className="text-gray-400 text-sm leading-relaxed">The one used to sign in to the academy. {first}'s old password stops working.</p>
                    {error && <p role="alert" className="bg-rose-500/10 border border-rose-500/30 text-rose-300 text-sm rounded-xl px-4 py-3">{error}</p>}
                    <div className="flex gap-3">
                        <button type="button" disabled={busy} onClick={() => show(false)} className={quiet}>Cancel</button>
                        <button type="submit" disabled={busy} className="flex-1 bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-700 disabled:text-gray-400 text-white py-2.5 rounded-xl text-sm font-black transition">
                            {busy ? 'Resetting...' : 'Give a new password'}
                        </button>
                    </div>
                </form>
            ) : (
                <div className="flex justify-between items-center gap-4 flex-wrap">
                    <p className="text-gray-400 text-sm">If {first} forgot their password, you can give them a new one.</p>
                    <button type="button" onClick={() => show(true)} className={quiet}>Reset password</button>
                </div>
            )}
        </section>
    );
}
