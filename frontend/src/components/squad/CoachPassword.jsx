import React, { useEffect, useRef, useState } from 'react';
import api from '../../api';
import { Field } from '../profile/ProfileFields';
import Close from '../common/Close';
import { Go, Problem } from '../../pages/landing/Form';
import { passwordProblems, reason } from '../profile/profile';

const EMPTY = { current: '', password: '', again: '' };
const FIRST = 'coachFirstPassword';

/** Whether this coach signed in with the password every academy starts with. */
export const usesFirstPassword = () => localStorage.getItem(FIRST) === '1';
export const noteFirstPassword = (yes) => (yes ? localStorage.setItem(FIRST, '1') : localStorage.removeItem(FIRST));

/** Gyms have trainers and members. */
const words = () => (localStorage.getItem('academyType') === 'gym' ? ['trainer', 'members'] : ['coach', 'athletes']);

const NEW = 'newAcademyCoachPassword';

/** The first coach password, only on the device that has just set this academy up, until a coach signs in. */
export function newAcademyPassword() {
    try {
        const [id, password] = JSON.parse(localStorage.getItem(NEW) || '[]');
        return id && id === localStorage.getItem('academyId') ? password : '';
    } catch { return ''; }
}
export const forgetNewAcademyPassword = () => localStorage.removeItem(NEW);

/** Shown until the first password is changed: it is the same for every new academy. */
export function FirstPasswordNotice({ onChange }) {
    const [staff] = words();
    return (
        <div className="rounded-2xl p-4 mb-6 border bg-amber-500/10 border-amber-500/30 flex items-center justify-between gap-4 flex-wrap">
            <div>
                <p className="text-amber-400 text-sm font-black">Choose your own {staff} password</p>
                <p className="text-gray-300 text-sm mt-0.5">You're still using the first one, which is the same for every new academy.</p>
            </div>
            <button type="button" onClick={onChange} className="bg-indigo-600 hover:bg-indigo-500 text-white px-5 py-2.5 rounded-xl text-sm font-black transition">Change password</button>
        </div>
    );
}

/**
 * A coach's own password. The head coach can also give one to a coach who
 * looks after a single sport. The server checks the current one.
 */
export default function CoachPassword({ academyId, sports = [], onClose, onChanged }) {
    const mine = localStorage.getItem('coachSport') || '';
    const [whose, setWhose] = useState(mine);
    const [typed, setTyped] = useState(EMPTY);
    const [tried, setTried] = useState(false);
    const [refused, setRefused] = useState({});
    const [error, setError] = useState('');
    const [state, setState] = useState('idle');
    const busy = state === 'busy';
    const [done, setDone] = useState('');
    const form = useRef(null);
    const forOther = whose !== mine;
    const [staff, members] = words();
    const title = `${staff[0].toUpperCase()}${staff.slice(1)} password`;

    useEffect(() => {
        const key = (e) => e.key === 'Escape' && !busy && onClose();
        window.addEventListener('keydown', key);
        return () => window.removeEventListener('keydown', key);
    }, [busy, onClose]);

    const wrong = passwordProblems(typed);
    const errors = { ...(tried ? wrong : {}), ...refused };
    const focusWrong = () => requestAnimationFrame(() => form.current?.querySelector('[aria-invalid="true"]')?.focus());
    const pick = (s) => { setWhose(s); setTyped(EMPTY); setTried(false); setRefused({}); setError(''); setDone(''); setState('idle'); };

    const save = async (e) => {
        e.preventDefault();
        if (busy) return;
        setTried(true);
        if (Object.keys(wrong).length) { focusWrong(); return; }
        setState('busy');
        setError('');
        try {
            await api.post('/auth/coach-password', {
                academy_id: academyId, coach_sport: whose, current_password: typed.current.trim(), new_password: typed.password.trim(),
            }, { timeout: 90000 });
            setState('idle');
            if (!forOther) { noteFirstPassword(false); onChanged?.(); }
            setDone(forOther ? `${whose} coach password saved. Give it to them yourself.` : 'Password changed. Use the new one next time you log in.');
            setTyped(EMPTY);
            setTried(false);
        } catch (err) {
            setState('failed');
            const status = err?.response?.status;
            if (status === 403) { setRefused({ current: reason(err, "Your current password isn't right.") }); focusWrong(); }
            else if (status === 422) { setRefused({ password: reason(err, 'Choose a different password.') }); focusWrong(); }
            else if (status === 429) setError('Too many tries. Wait a minute and try again.');
            else setError(reason(err, "The password didn't change. Check your connection and try again."));
        }
    };

    const box = (key, label, more) => (
        <Field label={label} type="password" value={typed[key]} error={errors[key]} maxLength={72} {...more}
            onChange={(e) => { const { value } = e.target; setTyped((t) => ({ ...t, [key]: value })); setRefused({}); setError(''); setState('idle'); }} />
    );
    const chip = (key, label) => (
        <button key={key} type="button" aria-pressed={whose === key} disabled={busy} onClick={() => pick(key)}
            className={`px-4 py-2 rounded-full t-label font-semibold border ${whose === key ? 'bg-accent border-accent text-on' : 'border-soft/40 text-soft hover:border-soft hover:text-ink'}`}>{label}</button>
    );

    return (
        <div className="pop" onClick={() => !busy && onClose()}>
            <div role="dialog" aria-modal="true" aria-label={title} onClick={(e) => e.stopPropagation()}
                className="max-w-md p-6">
                <div className="flex justify-between items-start gap-4 mb-6">
                    <div>
                        <h2 className="t-sub">{title}</h2>
                        <p className="text-soft t-label mt-2">Only for {staff === 'coach' ? 'coaches' : 'trainers'}. It's separate from the academy's password, which your {members} know.</p>
                    </div>
                    <Close disabled={busy} onClick={onClose} />
                </div>
                {!mine && sports.length > 0 && (
                    <div className="mb-6">
                        <p className="text-soft t-label font-semibold mb-2">Whose password?</p>
                        <div className="flex gap-2 flex-wrap">{chip('', 'Mine')}{sports.map((s) => chip(s, `${s} coach`))}</div>
                    </div>
                )}
                {done ? (
                    <div role="status">
                        <p className="text-go t-body">{done}</p>
                        <button type="button" onClick={onClose} className="btn w-full mt-6 py-4 rounded-xl t-body font-semibold">Done</button>
                    </div>
                ) : (
                    <form ref={form} onSubmit={save} noValidate className="space-y-6">
                        {box('current', forOther ? 'Your own password' : 'Current password', { autoComplete: 'current-password', autoFocus: true })}
                        {box('password', forOther ? `New password for the ${whose} coach` : 'New password', { autoComplete: 'new-password', placeholder: 'At least 8 characters' })}
                        {box('again', 'Type the new one again', { autoComplete: 'new-password' })}
                        {!mine && !forOther && usesFirstPassword() && sports.length > 0 && (
                            <p className="text-soft t-label">This also switches off the first passwords for coaches of one sport. You can give each of them a new one here.</p>
                        )}
                        <Problem>{error}</Problem>
                        <Go state={state} busy="Saving...">Save new password</Go>
                    </form>
                )}
            </div>
        </div>
    );
}
