import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import axios from 'axios';
import API_BASE_URL from '../../config';
import { academyIn, leave } from '../../passes';
import LineIcon from './LineIcon';
import { Arrow, Go, Input, Problem, success } from './Form';

const TYPES = [
    { value: 'sport', label: 'Sport academy', text: 'Training load and injury risk' },
    { value: 'gym', label: 'Gym or fitness', text: 'Workouts and muscle groups' },
];

/** Signing in to an academy, or setting up a new one. `tab` is 'signin' or 'signup'. */
export default function SignIn({ tab, onTab }) {
    const navigate = useNavigate();
    const [form, setForm] = useState({ name: '', email: '', password: '', again: '', type: 'sport' });
    const [error, setError] = useState('');
    const [done, setDone] = useState('');
    const [go, setGo] = useState('idle');
    const joining = tab === 'signup';
    const put = (k) => (e) => { setForm((f) => ({ ...f, [k]: e.target.value })); setError(''); setGo('idle'); };
    const known = academyIn() && localStorage.getItem('academyName');

    const enter = (data) => {
        leave();
        localStorage.removeItem('family');
        localStorage.setItem('academyId', data.academy_id);
        localStorage.setItem('academyPass', data.pass);
        localStorage.setItem('academyName', data.academy_name);
        localStorage.setItem('plan', data.plan);
        localStorage.setItem('trialEndsAt', data.trial_ends_at || '');
        localStorage.setItem('academyType', data.academy_type || 'sport');
        if (data.first_coach_password) localStorage.setItem('newAcademyCoachPassword', JSON.stringify([data.academy_id, data.first_coach_password]));
        if (data.session_time) localStorage.setItem('sessionTime', JSON.stringify(data.session_time));
        navigate('/login');
    };

    const submit = async (e) => {
        e.preventDefault();
        if (go === 'busy' || go === 'done') return;
        const email = form.email.trim();
        if (!email || !form.password.trim() || (joining && !form.name.trim())) { setError(joining ? 'Fill in every box.' : 'Enter your email and password.'); return; }
        if (joining && form.password !== form.again) { setError('The two passwords are not the same.'); return; }
        if (joining && form.password.length < 6) { setError('Use at least 6 characters for the password.'); return; }
        setGo('busy');
        setError('');
        try {
            if (joining) {
                const { data } = await axios.post(`${API_BASE_URL}/auth/register-academy`, { name: form.name.trim(), email: email.toLowerCase(), password: form.password, academy_type: form.type }, { timeout: 90000 });
                setDone(`${form.name.trim()} is ready. Signing you in.`);
                setGo('done');
                setTimeout(() => enter(data), 1200);
            } else {
                const { data } = await axios.post(`${API_BASE_URL}/auth/academy-login`, { email, password: form.password }, { timeout: 90000 });
                await success(setGo);
                enter(data);
            }
        } catch (err) {
            setGo('failed');
            const why = err.response?.data?.detail;
            setError(typeof why === 'string' ? why
                : !err.response ? 'No answer from the server. Check your connection and try again.'
                    : joining ? 'The academy could not be created. Try again.' : "That didn't work. Check your email and password.");
        }
    };

    return (
        <section aria-label="Sign in or create your academy" className="rounded-xl border border-line bg-paper p-4 sm:p-6">
            <h2 className="t-sub text-ink">{joining ? 'Get started' : 'Sign in'}</h2>
            <p className="text-soft mt-2 mb-4">{joining ? 'Set up your academy in two minutes. Free for 14 days, then ₹2,500 a month.' : 'For coaches and athletes: your academy’s email and password. Parents use the link from their coach.'}</p>
            <div className="grid grid-cols-2 gap-1 rounded-xl ring-1 ring-inset ring-line p-1 mb-6">
                {[['signin', 'Sign in'], ['signup', 'Create academy']].map(([key, label]) => (
                    <button key={key} type="button" aria-pressed={tab === key} onClick={() => { setError(''); setGo('idle'); onTab(key); }}
                        className={`py-4 rounded-lg t-label font-semibold transition ${tab === key ? 'bg-accent text-ink' : 'text-soft hover:text-ink'}`}>{label}</button>
                ))}
            </div>
            {!joining && known && (
                <button type="button" onClick={() => navigate('/login')} className="w-full flex items-center justify-between gap-4 text-left rounded-xl border border-line hover:border-soft px-4 py-4 mb-4 transition">
                    <span className="text-ink font-semibold truncate">Continue to {known}</span><Arrow className="text-ink" />
                </button>
            )}
            <form onSubmit={submit} className="space-y-4" noValidate>
                {joining && (
                    <>
                        <Input id="academy-name" label="Academy name" type="text" value={form.name} onChange={put('name')} placeholder="For example, Pune Skating Club" autoComplete="organization" />
                        <div role="group" aria-label="Kind of academy" className="grid grid-cols-2 gap-2">
                            {TYPES.map((t) => (
                                <button key={t.value} type="button" aria-pressed={form.type === t.value} onClick={() => setForm((f) => ({ ...f, type: t.value }))}
                                    className={`rounded-xl p-4 text-left border transition ${form.type === t.value ? 'border-accent bg-accent/15' : 'border-line hover:border-soft'}`}>
                                    <LineIcon name={t.value} className={form.type === t.value ? 'text-ink' : 'text-soft'} />
                                    <span className="block text-ink t-label font-semibold mt-2">{t.label}</span>
                                    <span className="block text-soft t-label mt-1">{t.text}</span>
                                </button>
                            ))}
                        </div>
                    </>
                )}
                <Input id="academy-email" label={joining ? 'Email' : 'Email or academy name'} type="text" inputMode={joining ? 'email' : undefined} value={form.email} onChange={put('email')} autoComplete="username" autoCapitalize="none" />
                <Input id="academy-password" label="Password" type="password" value={form.password} onChange={put('password')} placeholder={joining ? 'At least 6 characters' : ''} autoComplete={joining ? 'new-password' : 'current-password'} />
                {joining && <Input id="academy-again" label="Type the password again" type="password" value={form.again} onChange={put('again')} autoComplete="new-password" />}
                <Problem>{error}</Problem>
                {done && <p role="status" className="border border-line text-go t-label rounded-xl px-4 py-4">{done}</p>}
                <Go state={go} busy={joining ? 'Creating' : 'Signing in'} done={joining ? 'Academy created' : 'Signed in'}>{joining ? 'Create academy' : 'Sign in'}</Go>
            </form>
        </section>
    );
}
