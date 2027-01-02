import React, { useRef, useState } from 'react';
import api from '../../api';
import { Go, Problem, success } from '../../pages/landing/Form';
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
    const [go, setGo] = useState('idle'); // what the button says: idle, busy, done or failed
    const busy = go === 'busy' || go === 'done';
    const [done, setDone] = useState(false);
    const form = useRef(null);

    const show = (on) => { setOpen(on); setTyped(EMPTY); setTried(false); setRefused({}); setError(''); setGo('idle'); if (on) setDone(false); };
    const focusWrong = () => requestAnimationFrame(() => form.current?.querySelector('[aria-invalid="true"]')?.focus());
    const wrong = passwordProblems(typed);
    const errors = { ...(tried ? wrong : {}), ...refused };

    const save = async (e) => {
        e.preventDefault();
        if (busy) return;
        setTried(true);
        if (Object.keys(wrong).length) { focusWrong(); return; }
        setGo('busy');
        setError('');
        try {
            await api.post('/auth/athlete-password', {
                academy_id: academyId,
                athlete_name: name,
                current_password: typed.current.trim(),
                new_password: typed.password.trim(),
            }, { timeout: 90000 });
            await success(setGo);
            show(false);
            setDone(true);
        } catch (err) {
            const status = err?.response?.status;
            if (status === 403) { setRefused({ current: reason(err, "Your current password isn't right.") }); focusWrong(); }
            else if (status === 429) setError('Too many tries. Wait a minute and try again.');
            else setError(reason(err, "Your password didn't change. Check your connection and try again."));
            setGo('failed');
        }
    };

    const box = (key, label, more) => (
        <Field label={label} type="password" value={typed[key]} error={errors[key]} maxLength={72} {...more}
            onChange={(e) => {
                const { value } = e.target; setTyped((t) => ({ ...t, [key]: value }));
                setRefused({}); setError(''); setGo('idle');
            }} />
    );

    if (!open) return (
        <div className="flex justify-between items-center gap-4 flex-wrap">
            <p role="status" className={done ? 'text-go font-semibold' : 'text-soft'}>
                {done ? 'Password changed. Use the new one next time you log in.' : 'You use it with your full name to log in.'}
            </p>
            <button type="button" onClick={() => show(true)} className="btn-line">Change password</button>
        </div>
    );
    return (
        <form ref={form} onSubmit={save} noValidate className="drop-in space-y-6">
            {box('current', 'Current password', { autoComplete: 'current-password', autoFocus: true })}
            <p className="text-soft t-label !mt-2">Never changed it? It's the one your {coach} gave you.</p>
            {box('password', 'New password', { autoComplete: 'new-password', placeholder: 'At least 8 characters' })}
            {box('again', 'Type the new one again', { autoComplete: 'new-password' })}
            <Problem>{error}</Problem>
            <div className="flex gap-4">
                <button type="button" disabled={busy} onClick={() => show(false)} className="btn-line min-h-[56px]">Cancel</button>
                <Go state={go} busy="Saving..." done="Changed">Change password</Go>
            </div>
        </form>
    );
}
