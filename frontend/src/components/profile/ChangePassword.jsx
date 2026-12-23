import React, { useRef, useState } from 'react';
import api from '../../api';
import { Field } from './ProfileFields';
import { passwordProblems, reason } from './profile';

const EMPTY = { current: '', password: '', again: '' };

/** The current password, then the new one twice. The server checks the first. */
export default function ChangePassword({ academyId, name, coach }) {
    const [open, setOpen] = useState(false);
    const [typed, setTyped] = useState(EMPTY);
    const [tried, setTried] = useState(false);
    const [refused, setRefused] = useState({}); // the server's answer, by field
    const [error, setError] = useState('');
    const [busy, setBusy] = useState(false);
    const [done, setDone] = useState(false);
    const form = useRef(null);

    const show = (on) => { setOpen(on); setTyped(EMPTY); setTried(false); setRefused({}); setError(''); if (on) setDone(false); };
    const focusWrong = () => requestAnimationFrame(() => form.current?.querySelector('[aria-invalid="true"]')?.focus());
    const wrong = passwordProblems(typed);
    const errors = { ...(tried ? wrong : {}), ...refused };

    const save = async (e) => {
        e.preventDefault();
        if (busy) return;
        setTried(true);
        if (Object.keys(wrong).length) { focusWrong(); return; }
        setBusy(true);
        setError('');
        try {
            await api.post('/auth/athlete-password', {
                academy_id: academyId,
                athlete_name: name,
                current_password: typed.current.trim(),
                new_password: typed.password.trim(),
            }, { timeout: 90000 });
            show(false);
            setDone(true);
        } catch (err) {
            const status = err?.response?.status;
            if (status === 403) { setRefused({ current: reason(err, "Your current password isn't right.") }); focusWrong(); }
            else if (status === 429) setError('Too many tries. Wait a minute and try again.');
            else setError(reason(err, "Your password didn't change. Check your connection and try again."));
        } finally { setBusy(false); }
    };

    const box = (key, label, more) => (
        <Field label={label} type="password" value={typed[key]} error={errors[key]} maxLength={72} {...more}
            onChange={(e) => {
                const { value } = e.target; setTyped((t) => ({ ...t, [key]: value }));
                setRefused({}); setError('');
            }} />
    );

    if (!open) return (
        <div className="flex justify-between items-center gap-4 flex-wrap">
            <p role="status" className={`text-sm ${done ? 'text-emerald-400 font-bold' : 'text-gray-400'}`}>
                {done ? 'Password changed. Use the new one next time you log in.' : 'You use it with your full name to log in.'}
            </p>
            <button type="button" onClick={() => show(true)} className="border border-gray-600 text-gray-200 hover:border-gray-400 px-4 py-2 rounded-xl text-sm font-bold transition">Change password</button>
        </div>
    );
    return (
        <form ref={form} onSubmit={save} noValidate className="drop-in space-y-5">
            {box('current', 'Current password', { autoComplete: 'current-password', autoFocus: true })}
            <p className="text-gray-500 text-xs !mt-2">Never changed it? It's the one your {coach} gave you.</p>
            {box('password', 'New password', { autoComplete: 'new-password', placeholder: 'At least 8 characters' })}
            {box('again', 'Type the new one again', { autoComplete: 'new-password' })}
            {error && <p role="alert" className="bg-rose-500/10 border border-rose-500/30 text-rose-300 text-sm rounded-xl px-4 py-3">{error}</p>}
            <div className="flex gap-3">
                <button type="button" disabled={busy} onClick={() => show(false)} className="border border-gray-600 text-gray-200 hover:border-gray-400 px-5 py-3 rounded-xl text-sm font-bold transition">Cancel</button>
                <button type="submit" disabled={busy} className="flex-1 bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-700 disabled:text-gray-400 text-white py-3 rounded-xl text-sm font-black transition">
                    {busy ? 'Saving...' : 'Change password'}
                </button>
            </div>
        </form>
    );
}
